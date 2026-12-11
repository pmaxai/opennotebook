import XCTest
@testable import OpenNotebook

final class NoteTitleGeneratorTests: XCTestCase {
    func testCustomTitleTakesPrecedence() {
        let meta = NoteMetadata(title: "Project Kickoff", textPreview: "Other text")
        XCTAssertEqual(NoteTitleGenerator.displayTitle(for: meta), "Project Kickoff")
    }

    func testDerivesTitleFromTextPreviewAndTruncatesLongLines() {
        let longLine = String(repeating: "A", count: 65)
        let meta = NoteMetadata(title: nil, textPreview: longLine)
        let title = NoteTitleGenerator.displayTitle(for: meta)
        XCTAssertTrue(title.hasSuffix("…"))
        XCTAssertLessThanOrEqual(title.count, NoteTitleGenerator.maxDerivedLength + 1)
    }

    func testActiveNoteWithoutTextShowsCurrentNote() {
        let meta = NoteMetadata(title: nil, cutAt: nil, textPreview: nil)
        XCTAssertEqual(NoteTitleGenerator.displayTitle(for: meta), "Current Note")
    }

    func testCutNoteWithoutTextUsesFormattedCutDate() {
        let date = Date(timeIntervalSince1970: 1_765_483_500)
        let meta = NoteMetadata(title: nil, createdAt: date, updatedAt: date, cutAt: date, textPreview: nil)
        let title = NoteTitleGenerator.displayTitle(
            for: meta,
            locale: Locale(identifier: "en_US_POSIX"),
            timeZone: TimeZone(secondsFromGMT: 0)!
        )
        XCTAssertFalse(title.isEmpty)
        XCTAssertNotEqual(title, "Current Note")
        XCTAssertTrue(title.contains("·"))
    }
}
