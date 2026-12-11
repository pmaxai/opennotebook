import UIKit
import XCTest
@testable import OpenNotebook

@MainActor
final class NotebookStoreTests: XCTestCase {
    private var tempDir: URL!
    private var repository: FileNoteRepository!
    private var store: NotebookStore!

    override func setUpWithError() throws {
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("NotebookStoreTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        repository = FileNoteRepository(baseDirectoryURL: tempDir)
        store = NotebookStore(repository: repository)
    }

    override func tearDownWithError() throws {
        store = nil
        if let tempDir {
            try? FileManager.default.removeItem(at: tempDir)
        }
    }

    func testBootstrapCreatesActiveEndlessNote() {
        XCTAssertEqual(store.notes.count, 1)
        XCTAssertTrue(store.isViewingActiveNote)
        XCTAssertTrue(store.savedNotes.isEmpty)
        XCTAssertTrue(store.currentDocument.isEmpty)
    }

    func testCutOnEmptyNoteDoesNotCreateArchivedNote() {
        let originalID = store.activeNoteID
        let didCut = store.performCut()
        XCTAssertFalse(didCut)
        XCTAssertEqual(store.activeNoteID, originalID)
        XCTAssertTrue(store.savedNotes.isEmpty)
    }

    func testTextBlockAndCutAndUndoCutWorkflow() {
        let firstActiveID = store.activeNoteID
        let blockID = store.addTextBlock(at: CGPoint(x: 40, y: 100), canvasWidth: 390, viewportHeight: 844)
        var block = store.currentDocument.textBlocks.first(where: { $0.id == blockID })!
        block.text = "Remember to buy coffee"
        store.updateTextBlock(block, viewportHeight: 844)

        let didCut = store.performCut()
        XCTAssertTrue(didCut)
        XCTAssertNotEqual(store.activeNoteID, firstActiveID)
        XCTAssertEqual(store.savedNotes.count, 1)
        XCTAssertEqual(store.savedNotes.first?.id, firstActiveID)
        XCTAssertEqual(store.savedNotes.first?.textPreview, "Remember to buy coffee")
        XCTAssertTrue(store.currentDocument.isEmpty)

        // Undo the cut
        store.undoLastCut()
        XCTAssertEqual(store.activeNoteID, firstActiveID)
        XCTAssertEqual(store.selectedNoteID, firstActiveID)
        XCTAssertTrue(store.savedNotes.isEmpty)
        XCTAssertEqual(store.currentDocument.textBlocks.first?.text, "Remember to buy coffee")
    }

    func testPhotoPlacementCommitToggleAndDelete() {
        store.beginPhotoPlacement(rawRect: CGRect(x: 40, y: 120, width: 200, height: 150), canvasWidth: 390)
        XCTAssertNotNil(store.pendingPhotoRect)

        let sampleImage = makeSolidImage(size: CGSize(width: 400, height: 300))
        store.commitPhotoPlacement(image: sampleImage, viewportHeight: 844)

        XCTAssertNil(store.pendingPhotoRect)
        XCTAssertEqual(store.currentDocument.photoBlocks.count, 1)
        XCTAssertEqual(store.currentDocument.metadata.photoCount, 1)

        let photoID = store.currentDocument.photoBlocks[0].id
        XCTAssertEqual(store.currentDocument.photoBlocks[0].contentMode, .fill)

        store.togglePhotoFillMode(id: photoID)
        XCTAssertEqual(store.currentDocument.photoBlocks[0].contentMode, .fit)

        store.deletePhotoBlock(id: photoID)
        XCTAssertTrue(store.currentDocument.photoBlocks.isEmpty)
        XCTAssertEqual(store.currentDocument.metadata.photoCount, 0)
    }

    func testEmptyTextBlockCleanupRemovesBlankBlock() {
        let blockID = store.addTextBlock(at: CGPoint(x: 40, y: 100), canvasWidth: 390, viewportHeight: 844)
        XCTAssertEqual(store.currentDocument.textBlocks.count, 1)

        store.cleanupEmptyTextBlockIfNeeded(id: blockID)
        XCTAssertTrue(store.currentDocument.textBlocks.isEmpty)
    }

    func testRenameAndDeleteSavedNote() {
        let blockID = store.addTextBlock(at: CGPoint(x: 30, y: 60), canvasWidth: 390, viewportHeight: 844)
        var block = store.currentDocument.textBlocks.first(where: { $0.id == blockID })!
        block.text = "Draft idea"
        store.updateTextBlock(block, viewportHeight: 844)

        let archivedID = store.activeNoteID
        XCTAssertTrue(store.performCut())

        store.renameNote(id: archivedID, newTitle: "Architecture Ideas")
        XCTAssertEqual(store.savedNotes.first?.title, "Architecture Ideas")

        store.selectNote(id: archivedID)
        XCTAssertFalse(store.isViewingActiveNote)

        store.deleteNote(id: archivedID)
        XCTAssertTrue(store.savedNotes.isEmpty)
        XCTAssertTrue(store.isViewingActiveNote)
    }

    private func makeSolidImage(size: CGSize) -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { context in
            UIColor.systemTeal.setFill()
            context.fill(CGRect(origin: .zero, size: size))
        }
    }
}
