import XCTest
@testable import OpenNotebook

final class FileNoteRepositoryTests: XCTestCase {
    private var tempDir: URL!
    private var repository: FileNoteRepository!

    override func setUpWithError() throws {
        tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("OpenNotebookTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        repository = FileNoteRepository(baseDirectoryURL: tempDir)
    }

    override func tearDownWithError() throws {
        if let tempDir {
            try? FileManager.default.removeItem(at: tempDir)
        }
    }

    func testSaveAndLoadRoundTrip() throws {
        let noteID = UUID()
        let textBlock = TextBlock(
            text: "Meeting agenda",
            frame: CodableRect(x: 24, y: 40, width: 280, height: 60),
            fontStyle: .heading,
            zIndex: 1
        )
        let photoBlock = PhotoBlock(
            imageFilename: "sample.jpg",
            frame: CodableRect(x: 24, y: 120, width: 200, height: 150),
            contentMode: .fit,
            zIndex: 2
        )
        let meta = NoteMetadata(
            id: noteID,
            title: "Sprint Notes",
            canvasHeight: 2400,
            canvasWidth: 390,
            hasInk: true,
            textPreview: "Meeting agenda",
            photoCount: 1
        )
        let doc = NoteDocument(
            metadata: meta,
            drawingData: Data([0x01, 0x02, 0x03]),
            textBlocks: [textBlock],
            photoBlocks: [photoBlock]
        )

        try repository.saveNote(doc)
        _ = try repository.saveImageData(Data([0xFF, 0xD8, 0xFF]), filename: "sample.jpg", forNote: noteID)

        let loaded = try repository.loadNote(id: noteID)
        XCTAssertEqual(loaded.metadata.id, noteID)
        XCTAssertEqual(loaded.metadata.title, "Sprint Notes")
        XCTAssertEqual(loaded.textBlocks, [textBlock])
        XCTAssertEqual(loaded.photoBlocks, [photoBlock])
        XCTAssertEqual(loaded.drawingData, Data([0x01, 0x02, 0x03]))
        XCTAssertTrue(FileManager.default.fileExists(atPath: repository.imageURL(filename: "sample.jpg", forNote: noteID).path))
    }

    func testRebuildIndexWhenIndexFileIsRemoved() throws {
        let first = NoteDocument(metadata: NoteMetadata(title: "Active"))
        let second = NoteDocument(metadata: NoteMetadata(title: "Archived", cutAt: Date()))
        try repository.saveNote(first)
        try repository.saveNote(second)

        let indexURL = tempDir.appendingPathComponent("Notes/index.json")
        try FileManager.default.removeItem(at: indexURL)

        let rebuilt = try repository.loadIndex()
        XCTAssertEqual(rebuilt.count, 2)
        XCTAssertEqual(rebuilt.first?.title, "Active")
    }

    func testDeleteRemovesNoteFromIndexAndDisk() throws {
        let doc = NoteDocument(metadata: NoteMetadata(title: "To Delete", cutAt: Date()))
        try repository.saveNote(doc)
        try repository.deleteNote(id: doc.metadata.id)

        let index = try repository.loadIndex()
        XCTAssertTrue(index.isEmpty)
        XCTAssertThrowsError(try repository.loadNote(id: doc.metadata.id))
    }
}
