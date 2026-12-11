import Foundation
import Observation
import PencilKit
import UIKit

struct CutUndoSnapshot: Equatable {
    let previousActiveID: UUID
    let replacementActiveID: UUID
}

@MainActor
@Observable
final class NotebookStore {
    let repository: NoteRepository
    let growthEngine: CanvasGrowthEngine

    var notes: [NoteMetadata] = []
    var activeNoteID: UUID
    var selectedNoteID: UUID
    var currentDocument: NoteDocument

    var toolMode: CanvasToolMode = .draw
    var allowsFingerDrawingOnIPad: Bool = false
    var selectedBlockID: UUID?
    var pendingPhotoRect: CGRect?
    var canvasRevision: Int = 0
    var thumbnailVersion: Int = 0

    var canUndo: Bool = false
    var canRedo: Bool = false

    var toastMessage: String?
    var lastCutSnapshot: CutUndoSnapshot?

    private var saveTask: Task<Void, Never>?
    private var toastTask: Task<Void, Never>?

    init(
        repository: NoteRepository = FileNoteRepository(),
        growthEngine: CanvasGrowthEngine = CanvasGrowthEngine()
    ) {
        self.repository = repository
        self.growthEngine = growthEngine

        let initialMeta = NoteMetadata()
        self.activeNoteID = initialMeta.id
        self.selectedNoteID = initialMeta.id
        self.currentDocument = NoteDocument(metadata: initialMeta)

        bootstrap()
    }

    var isViewingActiveNote: Bool {
        selectedNoteID == activeNoteID
    }

    var activeNoteMetadata: NoteMetadata? {
        notes.first(where: { $0.id == activeNoteID })
    }

    var savedNotes: [NoteMetadata] {
        notes
            .filter { !$0.isActive }
            .sorted { ($0.cutAt ?? $0.updatedAt) > ($1.cutAt ?? $1.updatedAt) }
    }

    // MARK: - Lifecycle

    func bootstrap() {
        let loaded = (try? repository.loadIndex()) ?? []
        if let existingActive = loaded.first(where: { $0.isActive }),
           let doc = try? repository.loadNote(id: existingActive.id) {
            notes = loaded
            activeNoteID = existingActive.id
            selectedNoteID = existingActive.id
            currentDocument = doc
        } else {
            let fresh = NoteDocument(metadata: NoteMetadata())
            try? repository.saveNote(fresh)
            notes = (try? repository.loadIndex()) ?? [fresh.metadata]
            activeNoteID = fresh.metadata.id
            selectedNoteID = fresh.metadata.id
            currentDocument = fresh
        }
        canvasRevision += 1
    }

    func selectNote(id: UUID, saveCurrent: Bool = true) {
        guard id != selectedNoteID else { return }
        if saveCurrent {
            flushSave()
        } else {
            saveTask?.cancel()
        }
        selectedBlockID = nil
        pendingPhotoRect = nil

        if let doc = try? repository.loadNote(id: id) {
            selectedNoteID = id
            currentDocument = doc
            canvasRevision += 1
        }
    }

    func returnToActiveNote(saveCurrent: Bool = true) {
        selectNote(id: activeNoteID, saveCurrent: saveCurrent)
    }

    // MARK: - Canvas Updates

    func updateDrawing(_ drawing: PKDrawing, canvasWidth: CGFloat, viewportHeight: CGFloat) {
        currentDocument.drawingData = drawing.dataRepresentation()
        currentDocument.metadata.hasInk = !drawing.strokes.isEmpty
        currentDocument.metadata.canvasWidth = max(Double(canvasWidth), 320)
        currentDocument.metadata.updatedAt = Date()

        let strokeMaxY = drawing.strokes.isEmpty ? 0 : drawing.bounds.maxY
        expandCanvasIfNeeded(contentMaxY: strokeMaxY, viewportHeight: viewportHeight)
        syncCurrentMetadataIntoIndex()
        scheduleDebouncedSave()
    }

    func addTextBlock(at point: CGPoint, canvasWidth: CGFloat, viewportHeight: CGFloat) -> UUID {
        let safeWidth = max(canvasWidth, 320)
        let defaultWidth = min(max(safeWidth - 48, 220), 340)
        let clampedX = min(max(point.x - 16, 20), max(20, safeWidth - defaultWidth - 20))
        let clampedY = max(point.y - 16, 20)

        let nextZ = (currentDocument.textBlocks.map(\.zIndex).max() ?? 0) + 1
        let block = TextBlock(
            text: "",
            frame: CodableRect(x: Double(clampedX), y: Double(clampedY), width: Double(defaultWidth), height: 48),
            fontStyle: .body,
            zIndex: nextZ
        )
        currentDocument.textBlocks.append(block)
        selectedBlockID = block.id
        currentDocument.metadata.canvasWidth = Double(safeWidth)
        currentDocument.metadata.updatedAt = Date()
        expandCanvasIfNeeded(contentMaxY: CGFloat(block.frame.maxY), viewportHeight: viewportHeight)
        syncCurrentMetadataIntoIndex()
        scheduleDebouncedSave()
        return block.id
    }

    func updateTextBlock(_ updated: TextBlock, viewportHeight: CGFloat) {
        guard let index = currentDocument.textBlocks.firstIndex(where: { $0.id == updated.id }) else {
            return
        }
        currentDocument.textBlocks[index] = updated
        currentDocument.metadata.textPreview = currentDocument.firstTextLine
        currentDocument.metadata.updatedAt = Date()
        expandCanvasIfNeeded(contentMaxY: CGFloat(updated.frame.maxY), viewportHeight: viewportHeight)
        syncCurrentMetadataIntoIndex()
        scheduleDebouncedSave()
    }

    func cleanupEmptyTextBlockIfNeeded(id: UUID) {
        guard let index = currentDocument.textBlocks.firstIndex(where: { $0.id == id }) else {
            return
        }
        if currentDocument.textBlocks[index].text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            currentDocument.textBlocks.remove(at: index)
            if selectedBlockID == id {
                selectedBlockID = nil
            }
            currentDocument.metadata.textPreview = currentDocument.firstTextLine
            currentDocument.metadata.updatedAt = Date()
            syncCurrentMetadataIntoIndex()
            scheduleDebouncedSave()
        }
    }

    func deleteTextBlock(id: UUID) {
        currentDocument.textBlocks.removeAll { $0.id == id }
        if selectedBlockID == id {
            selectedBlockID = nil
        }
        currentDocument.metadata.textPreview = currentDocument.firstTextLine
        currentDocument.metadata.updatedAt = Date()
        syncCurrentMetadataIntoIndex()
        flushSave()
    }

    // MARK: - Photos

    func beginPhotoPlacement(rawRect: CGRect, canvasWidth: CGFloat) {
        let normalized = growthEngine.normalizedPhotoRect(
            from: rawRect,
            canvasWidth: canvasWidth,
            canvasHeight: CGFloat(currentDocument.metadata.canvasHeight)
        )
        currentDocument.metadata.canvasWidth = max(Double(canvasWidth), 320)
        pendingPhotoRect = normalized
    }

    func cancelPhotoPlacement() {
        pendingPhotoRect = nil
    }

    func commitPhotoPlacement(image: UIImage, viewportHeight: CGFloat) {
        guard let targetRect = pendingPhotoRect else { return }
        pendingPhotoRect = nil

        guard let jpegData = ImageProcessor.normalizedJPEGData(from: image) else {
            showToast("Could not process selected photo")
            return
        }

        let filename = "\(UUID().uuidString).jpg"
        do {
            _ = try repository.saveImageData(jpegData, filename: filename, forNote: currentDocument.metadata.id)
        } catch {
            showToast("Failed to save photo")
            return
        }

        let nextZ = (currentDocument.photoBlocks.map(\.zIndex).max() ?? 0) + 1
        let block = PhotoBlock(
            imageFilename: filename,
            frame: CodableRect(targetRect),
            contentMode: .fill,
            zIndex: nextZ
        )
        currentDocument.photoBlocks.append(block)
        currentDocument.metadata.photoCount = currentDocument.photoBlocks.count
        currentDocument.metadata.updatedAt = Date()
        selectedBlockID = block.id

        expandCanvasIfNeeded(contentMaxY: targetRect.maxY, viewportHeight: viewportHeight)
        syncCurrentMetadataIntoIndex()
        flushSave()
        toolMode = .select
    }

    func updatePhotoBlock(_ updated: PhotoBlock, viewportHeight: CGFloat) {
        guard let index = currentDocument.photoBlocks.firstIndex(where: { $0.id == updated.id }) else {
            return
        }
        currentDocument.photoBlocks[index] = updated
        currentDocument.metadata.updatedAt = Date()
        expandCanvasIfNeeded(contentMaxY: CGFloat(updated.frame.maxY), viewportHeight: viewportHeight)
        syncCurrentMetadataIntoIndex()
        scheduleDebouncedSave()
    }

    func togglePhotoFillMode(id: UUID) {
        guard let index = currentDocument.photoBlocks.firstIndex(where: { $0.id == id }) else {
            return
        }
        currentDocument.photoBlocks[index].contentMode = currentDocument.photoBlocks[index].contentMode.toggled
        currentDocument.metadata.updatedAt = Date()
        syncCurrentMetadataIntoIndex()
        flushSave()
    }

    func deletePhotoBlock(id: UUID) {
        guard let index = currentDocument.photoBlocks.firstIndex(where: { $0.id == id }) else {
            return
        }
        let filename = currentDocument.photoBlocks[index].imageFilename
        currentDocument.photoBlocks.remove(at: index)
        repository.deleteImage(filename: filename, forNote: currentDocument.metadata.id)
        if selectedBlockID == id {
            selectedBlockID = nil
        }
        currentDocument.metadata.photoCount = currentDocument.photoBlocks.count
        currentDocument.metadata.updatedAt = Date()
        syncCurrentMetadataIntoIndex()
        flushSave()
    }

    // MARK: - Cut Workflow

    @discardableResult
    func performCut() -> Bool {
        // If user is currently editing an archived note, save and switch to active note first
        if !isViewingActiveNote {
            flushSave()
            returnToActiveNote()
            showToast("Returned to current note")
            return false
        }

        // Remove any lingering blank text blocks before checking emptiness
        currentDocument.textBlocks.removeAll {
            $0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }

        if currentDocument.isEmpty {
            showToast("Nothing to cut yet")
            return false
        }

        saveTask?.cancel()
        let now = Date()
        currentDocument.metadata.cutAt = now
        currentDocument.metadata.updatedAt = now
        currentDocument.metadata.textPreview = currentDocument.firstTextLine
        currentDocument.metadata.photoCount = currentDocument.photoBlocks.count

        let archivedID = currentDocument.metadata.id
        try? repository.saveNote(currentDocument)
        renderAndSaveThumbnail(for: currentDocument)

        let freshMetadata = NoteMetadata(
            createdAt: now,
            updatedAt: now,
            cutAt: nil,
            canvasHeight: max(currentDocument.metadata.canvasWidth > 600 ? 1800 : 1400, 1400),
            canvasWidth: currentDocument.metadata.canvasWidth
        )
        let freshDocument = NoteDocument(metadata: freshMetadata)
        try? repository.saveNote(freshDocument)

        activeNoteID = freshMetadata.id
        selectedNoteID = freshMetadata.id
        currentDocument = freshDocument
        selectedBlockID = nil
        pendingPhotoRect = nil
        notes = (try? repository.loadIndex()) ?? notes
        canvasRevision += 1

        lastCutSnapshot = CutUndoSnapshot(
            previousActiveID: archivedID,
            replacementActiveID: freshMetadata.id
        )
        showToast("Note saved — fresh sheet ready", allowUndoCut: true)
        return true
    }

    func undoLastCut() {
        guard let snapshot = lastCutSnapshot else { return }
        lastCutSnapshot = nil

        // Only remove the replacement active note if it is still empty
        if activeNoteID == snapshot.replacementActiveID,
           let replacementDoc = try? repository.loadNote(id: snapshot.replacementActiveID),
           replacementDoc.isEmpty {
            try? repository.deleteNote(id: snapshot.replacementActiveID)
        } else {
            flushSave()
        }

        guard var restored = try? repository.loadNote(id: snapshot.previousActiveID) else {
            return
        }
        restored.metadata.cutAt = nil
        restored.metadata.updatedAt = Date()
        try? repository.saveNote(restored)

        activeNoteID = restored.metadata.id
        selectedNoteID = restored.metadata.id
        currentDocument = restored
        notes = (try? repository.loadIndex()) ?? notes
        canvasRevision += 1
        showToast("Cut undone")
    }

    // MARK: - Note Management

    func renameNote(id: UUID, newTitle: String) {
        let trimmed = newTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        let normalizedTitle: String? = trimmed.isEmpty ? nil : trimmed

        if id == currentDocument.metadata.id {
            currentDocument.metadata.title = normalizedTitle
            currentDocument.metadata.updatedAt = Date()
            syncCurrentMetadataIntoIndex()
            flushSave()
        } else if var doc = try? repository.loadNote(id: id) {
            doc.metadata.title = normalizedTitle
            doc.metadata.updatedAt = Date()
            try? repository.saveNote(doc)
            notes = (try? repository.loadIndex()) ?? notes
        }
    }

    func deleteNote(id: UUID) {
        guard id != activeNoteID else { return }
        if selectedNoteID == id {
            saveTask?.cancel()
        }
        try? repository.deleteNote(id: id)
        notes = (try? repository.loadIndex()) ?? notes.filter { $0.id != id }
        if selectedNoteID == id {
            returnToActiveNote(saveCurrent: false)
        }
    }

    // MARK: - Persistence & Helpers

    func flushSave() {
        saveTask?.cancel()
        currentDocument.metadata.textPreview = currentDocument.firstTextLine
        currentDocument.metadata.photoCount = currentDocument.photoBlocks.count
        try? repository.saveNote(currentDocument)
        renderAndSaveThumbnail(for: currentDocument)
        notes = (try? repository.loadIndex()) ?? notes
    }

    private func scheduleDebouncedSave() {
        saveTask?.cancel()
        saveTask = Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(450))
            guard !Task.isCancelled, let self else { return }
            self.flushSave()
        }
    }

    private func expandCanvasIfNeeded(contentMaxY: CGFloat, viewportHeight: CGFloat) {
        let required = growthEngine.requiredHeight(
            currentHeight: CGFloat(currentDocument.metadata.canvasHeight),
            viewportHeight: viewportHeight,
            contentMaxY: contentMaxY
        )
        if Double(required) > currentDocument.metadata.canvasHeight {
            currentDocument.metadata.canvasHeight = Double(required)
        }
    }

    private func syncCurrentMetadataIntoIndex() {
        if let idx = notes.firstIndex(where: { $0.id == currentDocument.metadata.id }) {
            notes[idx] = currentDocument.metadata
        } else {
            notes.insert(currentDocument.metadata, at: 0)
        }
    }

    private func renderAndSaveThumbnail(for document: NoteDocument) {
        if let data = ThumbnailRenderer.renderThumbnailData(for: document, repository: repository) {
            try? repository.saveThumbnailData(data, forNote: document.metadata.id)
            thumbnailVersion += 1
        }
    }

    private func showToast(_ message: String, allowUndoCut: Bool = false) {
        toastTask?.cancel()
        toastMessage = message
        if !allowUndoCut {
            lastCutSnapshot = nil
        }
        toastTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(allowUndoCut ? 5.5 : 2.5))
            guard !Task.isCancelled, let self else { return }
            self.toastMessage = nil
            if allowUndoCut {
                self.lastCutSnapshot = nil
            }
        }
    }
}
