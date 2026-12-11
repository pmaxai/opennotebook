import Foundation

struct NoteTitleGenerator: Sendable {
    static let maxDerivedLength = 48

    static func displayTitle(for metadata: NoteMetadata, locale: Locale = .current, timeZone: TimeZone = .current) -> String {
        if let customTitle = metadata.title?.trimmingCharacters(in: .whitespacesAndNewlines), !customTitle.isEmpty {
            return customTitle
        }

        if let preview = metadata.textPreview?.trimmingCharacters(in: .whitespacesAndNewlines), !preview.isEmpty {
            if preview.count <= maxDerivedLength {
                return preview
            }
            let prefixIndex = preview.index(preview.startIndex, offsetBy: maxDerivedLength)
            return String(preview[..<prefixIndex]).trimmingCharacters(in: .whitespaces) + "…"
        }

        if metadata.isActive {
            return "Current Note"
        }

        let referenceDate = metadata.cutAt ?? metadata.createdAt
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.timeZone = timeZone
        formatter.dateFormat = "MMM d, yyyy · HH:mm"
        return formatter.string(from: referenceDate)
    }

    static func subtitleDate(for metadata: NoteMetadata, locale: Locale = .current, timeZone: TimeZone = .current) -> String {
        let referenceDate = metadata.cutAt ?? metadata.updatedAt
        let formatter = DateFormatter()
        formatter.locale = locale
        formatter.timeZone = timeZone
        formatter.dateStyle = .medium
        formatter.timeStyle = .short
        return formatter.string(from: referenceDate)
    }
}
