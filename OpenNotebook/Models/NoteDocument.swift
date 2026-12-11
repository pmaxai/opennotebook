import Foundation
import PencilKit

struct NoteDocument: Equatable {
    var metadata: NoteMetadata
    var drawingData: Data
    var textBlocks: [TextBlock]
    var photoBlocks: [PhotoBlock]

    init(
        metadata: NoteMetadata = NoteMetadata(),
        drawingData: Data = Data(),
        textBlocks: [TextBlock] = [],
        photoBlocks: [PhotoBlock] = []
    ) {
        self.metadata = metadata
        self.drawingData = drawingData
        self.textBlocks = textBlocks
        self.photoBlocks = photoBlocks
    }

    var hasNonEmptyText: Bool {
        textBlocks.contains { !$0.text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    var isEmpty: Bool {
        !metadata.hasInk && !hasNonEmptyText && photoBlocks.isEmpty
    }

    var firstTextLine: String? {
        let sorted = textBlocks.sorted { lhs, rhs in
            if abs(lhs.frame.y - rhs.frame.y) > 12 {
                return lhs.frame.y < rhs.frame.y
            }
            return lhs.frame.x < rhs.frame.x
        }
        for block in sorted {
            let lines = block.text
                .components(separatedBy: .newlines)
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
            if let first = lines.first {
                return first
            }
        }
        return nil
    }

    func decodedDrawing() -> PKDrawing {
        guard !drawingData.isEmpty else { return PKDrawing() }
        return (try? PKDrawing(data: drawingData)) ?? PKDrawing()
    }
}
