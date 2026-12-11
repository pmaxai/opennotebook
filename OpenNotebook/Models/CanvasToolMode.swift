import Foundation

enum CanvasToolMode: String, CaseIterable, Identifiable, Sendable {
    case draw
    case text
    case photo
    case select

    var id: String { rawValue }

    var label: String {
        switch self {
        case .draw: return "Draw"
        case .text: return "Text"
        case .photo: return "Photo"
        case .select: return "Select"
        }
    }

    var systemImage: String {
        switch self {
        case .draw: return "pencil.tip"
        case .text: return "textbox"
        case .photo: return "photo.badge.plus"
        case .select: return "hand.point.up.left"
        }
    }

    var accessibilityHint: String {
        switch self {
        case .draw: return "Write or sketch with Apple Pencil or finger"
        case .text: return "Tap anywhere on the canvas to type text"
        case .photo: return "Drag a rectangle on the canvas to place a photo"
        case .select: return "Scroll the canvas and move or resize photos and text"
        }
    }
}
