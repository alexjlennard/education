import SwiftUI
import UniformTypeIdentifiers

/// Everything a grown-up would miss if the app were deleted: her progress and
/// their recordings of the letter sounds. It is saved only where they choose.
struct SavedCopy: Codable {
    enum Problem: Error { case notACopy, tooNew }

    static let currentVersion = 1

    var version = SavedCopy.currentVersion
    var saved = Date()
    var progress: ReadingProgress
    /// Letter sounds a grown-up recorded over the app's voice.
    var sounds: [String: Data] = [:]
    /// Missing in copies made before Meadow noted how she learns.
    var learning: [SessionRecord]?

    static func read(_ data: Data) throws -> SavedCopy {
        struct Label: Decodable { let version: Int }
        guard let label = try? JSONDecoder().decode(Label.self, from: data) else { throw Problem.notACopy }
        guard label.version <= currentVersion else { throw Problem.tooNew }
        guard let copy = try? JSONDecoder().decode(SavedCopy.self, from: data) else { throw Problem.notACopy }
        return copy
    }

    static func read(_ url: URL) throws -> SavedCopy {
        let isScoped = url.startAccessingSecurityScopedResource()
        defer { if isScoped { url.stopAccessingSecurityScopedResource() } }
        return try read(Data(contentsOf: url))
    }
}

/// Hands the copy to the system's save screen.
struct SavedCopyFile: FileDocument {
    static let readableContentTypes: [UTType] = [.json]
    let data: Data

    init(_ copy: SavedCopy) throws { data = try JSONEncoder().encode(copy) }
    init(configuration: ReadConfiguration) throws { data = configuration.file.regularFileContents ?? Data() }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper { FileWrapper(regularFileWithContents: data) }
}
