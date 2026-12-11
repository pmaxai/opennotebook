import Foundation

enum NoteRepositoryError: Error, LocalizedError {
    case noteNotFound(UUID)

    var errorDescription: String? {
        switch self {
        case .noteNotFound(let id):
            return "Note \(id.uuidString) could not be found."
        }
    }
}

final class FileNoteRepository: NoteRepository {
    private let notesRootURL: URL
    private let fileManager: FileManager
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    init(baseDirectoryURL: URL? = nil, fileManager: FileManager = .default) {
        self.fileManager = fileManager

        let resolvedBase: URL
        if let baseDirectoryURL {
            resolvedBase = baseDirectoryURL
        } else {
            let appSupport = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? fileManager.temporaryDirectory
            resolvedBase = appSupport.appendingPathComponent("OpenNotebook", isDirectory: true)
        }
        self.notesRootURL = resolvedBase.appendingPathComponent("Notes", isDirectory: true)

        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        self.encoder = encoder

        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        self.decoder = decoder

        try? fileManager.createDirectory(at: notesRootURL, withIntermediateDirectories: true)
    }

    private var indexFileURL: URL {
        notesRootURL.appendingPathComponent("index.json")
    }

    private func noteDirectoryURL(for id: UUID) -> URL {
        notesRootURL.appendingPathComponent(id.uuidString, isDirectory: true)
    }

    private func metadataURL(for id: UUID) -> URL {
        noteDirectoryURL(for: id).appendingPathComponent("metadata.json")
    }

    private func blocksURL(for id: UUID) -> URL {
        noteDirectoryURL(for: id).appendingPathComponent("blocks.json")
    }

    private func drawingURL(for id: UUID) -> URL {
        noteDirectoryURL(for: id).appendingPathComponent("drawing.pkdrawing")
    }

    private func imagesDirectoryURL(for id: UUID) -> URL {
        noteDirectoryURL(for: id).appendingPathComponent("images", isDirectory: true)
    }

    func thumbnailURL(forNote id: UUID) -> URL {
        noteDirectoryURL(for: id).appendingPathComponent("thumbnail.png")
    }

    func imageURL(filename: String, forNote id: UUID) -> URL {
        imagesDirectoryURL(for: id).appendingPathComponent(filename)
    }

    func loadIndex() throws -> [NoteMetadata] {
        try ensureRootDirectory()
        if fileManager.fileExists(atPath: indexFileURL.path),
           let data = try? Data(contentsOf: indexFileURL),
           let decoded = try? decoder.decode([NoteMetadata].self, from: data) {
            return sortMetadata(decoded)
        }
        return try rebuildIndexFromDisk()
    }

    func loadNote(id: UUID) throws -> NoteDocument {
        let metaURL = metadataURL(for: id)
        guard fileManager.fileExists(atPath: metaURL.path) else {
            throw NoteRepositoryError.noteNotFound(id)
        }

        let metaData = try Data(contentsOf: metaURL)
        let metadata = try decoder.decode(NoteMetadata.self, from: metaData)

        let blocks: NoteBlocksPayload
        let blocksFile = blocksURL(for: id)
        if fileManager.fileExists(atPath: blocksFile.path),
           let rawBlocks = try? Data(contentsOf: blocksFile),
           let decodedBlocks = try? decoder.decode(NoteBlocksPayload.self, from: rawBlocks) {
            blocks = decodedBlocks
        } else {
            blocks = NoteBlocksPayload()
        }

        let drawingFile = drawingURL(for: id)
        let drawingData = (try? Data(contentsOf: drawingFile)) ?? Data()

        return NoteDocument(
            metadata: metadata,
            drawingData: drawingData,
            textBlocks: blocks.textBlocks,
            photoBlocks: blocks.photoBlocks
        )
    }

    func saveNote(_ document: NoteDocument) throws {
        try ensureRootDirectory()
        let dir = noteDirectoryURL(for: document.metadata.id)
        try fileManager.createDirectory(at: dir, withIntermediateDirectories: true)

        let metaData = try encoder.encode(document.metadata)
        try metaData.write(to: metadataURL(for: document.metadata.id), options: .atomic)

        let blocksPayload = NoteBlocksPayload(
            textBlocks: document.textBlocks,
            photoBlocks: document.photoBlocks
        )
        let blocksData = try encoder.encode(blocksPayload)
        try blocksData.write(to: blocksURL(for: document.metadata.id), options: .atomic)

        try document.drawingData.write(to: drawingURL(for: document.metadata.id), options: .atomic)

        var currentIndex = (try? loadIndex()) ?? []
        if let existingIdx = currentIndex.firstIndex(where: { $0.id == document.metadata.id }) {
            currentIndex[existingIdx] = document.metadata
        } else {
            currentIndex.append(document.metadata)
        }
        try writeIndex(sortMetadata(currentIndex))
    }

    func deleteNote(id: UUID) throws {
        let dir = noteDirectoryURL(for: id)
        if fileManager.fileExists(atPath: dir.path) {
            try fileManager.removeItem(at: dir)
        }
        var currentIndex = (try? loadIndex()) ?? []
        currentIndex.removeAll { $0.id == id }
        try writeIndex(sortMetadata(currentIndex))
    }

    func saveImageData(_ data: Data, filename: String, forNote id: UUID) throws -> URL {
        let imgDir = imagesDirectoryURL(for: id)
        try fileManager.createDirectory(at: imgDir, withIntermediateDirectories: true)
        let destination = imgDir.appendingPathComponent(filename)
        try data.write(to: destination, options: .atomic)
        return destination
    }

    func deleteImage(filename: String, forNote id: UUID) {
        let target = imageURL(filename: filename, forNote: id)
        try? fileManager.removeItem(at: target)
    }

    func saveThumbnailData(_ data: Data, forNote id: UUID) throws {
        let dir = noteDirectoryURL(for: id)
        try fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
        try data.write(to: thumbnailURL(forNote: id), options: .atomic)
    }

    // MARK: - Private

    private func ensureRootDirectory() throws {
        if !fileManager.fileExists(atPath: notesRootURL.path) {
            try fileManager.createDirectory(at: notesRootURL, withIntermediateDirectories: true)
        }
    }

    private func writeIndex(_ entries: [NoteMetadata]) throws {
        let data = try encoder.encode(entries)
        try data.write(to: indexFileURL, options: .atomic)
    }

    private func rebuildIndexFromDisk() throws -> [NoteMetadata] {
        let contents = try fileManager.contentsOfDirectory(
            at: notesRootURL,
            includingPropertiesForKeys: [.isDirectoryKey],
            options: [.skipsHiddenFiles]
        )
        var results: [NoteMetadata] = []
        for url in contents {
            let metaFile = url.appendingPathComponent("metadata.json")
            guard fileManager.fileExists(atPath: metaFile.path),
                  let data = try? Data(contentsOf: metaFile),
                  let meta = try? decoder.decode(NoteMetadata.self, from: data) else {
                continue
            }
            results.append(meta)
        }
        let sorted = sortMetadata(results)
        try? writeIndex(sorted)
        return sorted
    }

    private func sortMetadata(_ list: [NoteMetadata]) -> [NoteMetadata] {
        list.sorted { lhs, rhs in
            if lhs.isActive != rhs.isActive {
                return lhs.isActive
            }
            let leftDate = lhs.cutAt ?? lhs.updatedAt
            let rightDate = rhs.cutAt ?? rhs.updatedAt
            return leftDate > rightDate
        }
    }
}
