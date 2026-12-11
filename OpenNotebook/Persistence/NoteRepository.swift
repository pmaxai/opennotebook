import Foundation

protocol NoteRepository {
    func loadIndex() throws -> [NoteMetadata]
    func loadNote(id: UUID) throws -> NoteDocument
    func saveNote(_ document: NoteDocument) throws
    func deleteNote(id: UUID) throws
    func saveImageData(_ data: Data, filename: String, forNote id: UUID) throws -> URL
    func deleteImage(filename: String, forNote id: UUID)
    func imageURL(filename: String, forNote id: UUID) -> URL
    func saveThumbnailData(_ data: Data, forNote id: UUID) throws
    func thumbnailURL(forNote id: UUID) -> URL
}
