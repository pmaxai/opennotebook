import CoreGraphics
import Foundation

struct CodableRect: Codable, Equatable, Hashable, Sendable {
    var x: Double
    var y: Double
    var width: Double
    var height: Double

    init(x: Double, y: Double, width: Double, height: Double) {
        self.x = x
        self.y = y
        self.width = width
        self.height = height
    }

    init(_ rect: CGRect) {
        self.x = Double(rect.origin.x)
        self.y = Double(rect.origin.y)
        self.width = Double(rect.size.width)
        self.height = Double(rect.size.height)
    }

    var cgRect: CGRect {
        CGRect(x: x, y: y, width: width, height: height)
    }

    var maxY: Double {
        y + height
    }
}

enum TextFontStyle: String, Codable, CaseIterable, Identifiable, Sendable {
    case small
    case body
    case heading

    var id: String { rawValue }

    var pointSize: CGFloat {
        switch self {
        case .small: return 14
        case .body: return 18
        case .heading: return 24
        }
    }

    var isBold: Bool {
        self == .heading
    }

    var shortLabel: String {
        switch self {
        case .small: return "S"
        case .body: return "M"
        case .heading: return "L"
        }
    }

    var next: TextFontStyle {
        switch self {
        case .small: return .body
        case .body: return .heading
        case .heading: return .small
        }
    }
}

struct TextBlock: Codable, Identifiable, Equatable, Sendable {
    let id: UUID
    var text: String
    var frame: CodableRect
    var fontStyle: TextFontStyle
    var zIndex: Int

    init(
        id: UUID = UUID(),
        text: String = "",
        frame: CodableRect,
        fontStyle: TextFontStyle = .body,
        zIndex: Int = 0
    ) {
        self.id = id
        self.text = text
        self.frame = frame
        self.fontStyle = fontStyle
        self.zIndex = zIndex
    }
}

enum PhotoFillMode: String, Codable, CaseIterable, Sendable {
    case fill
    case fit

    var toggled: PhotoFillMode {
        self == .fill ? .fit : .fill
    }

    var label: String {
        self == .fill ? "Fill" : "Fit"
    }
}

struct PhotoBlock: Codable, Identifiable, Equatable, Sendable {
    let id: UUID
    var imageFilename: String
    var frame: CodableRect
    var contentMode: PhotoFillMode
    var zIndex: Int

    init(
        id: UUID = UUID(),
        imageFilename: String,
        frame: CodableRect,
        contentMode: PhotoFillMode = .fill,
        zIndex: Int = 0
    ) {
        self.id = id
        self.imageFilename = imageFilename
        self.frame = frame
        self.contentMode = contentMode
        self.zIndex = zIndex
    }
}

struct NoteBlocksPayload: Codable, Equatable, Sendable {
    var textBlocks: [TextBlock]
    var photoBlocks: [PhotoBlock]

    init(textBlocks: [TextBlock] = [], photoBlocks: [PhotoBlock] = []) {
        self.textBlocks = textBlocks
        self.photoBlocks = photoBlocks
    }
}
