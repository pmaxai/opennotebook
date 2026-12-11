import Foundation

struct NoteMetadata: Codable, Identifiable, Equatable, Sendable {
    let id: UUID
    var title: String?
    var createdAt: Date
    var updatedAt: Date
    var cutAt: Date?
    var canvasHeight: Double
    var canvasWidth: Double
    var hasInk: Bool
    var textPreview: String?
    var photoCount: Int

    var isActive: Bool {
        cutAt == nil
    }

    init(
        id: UUID = UUID(),
        title: String? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        cutAt: Date? = nil,
        canvasHeight: Double = 1600,
        canvasWidth: Double = 390,
        hasInk: Bool = false,
        textPreview: String? = nil,
        photoCount: Int = 0
    ) {
        self.id = id
        self.title = title
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.cutAt = cutAt
        self.canvasHeight = canvasHeight
        self.canvasWidth = canvasWidth
        self.hasInk = hasInk
        self.textPreview = textPreview
        self.photoCount = photoCount
    }
}
