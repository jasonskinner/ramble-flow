import Foundation

public enum WhisperModel: String, CaseIterable, Sendable {
    case baseEn = "base.en"
    case smallEn = "small.en"
    case largeV3Turbo = "large-v3-turbo"

    /// Folder name in the argmaxinc/whisperkit-coreml Hugging Face repo.
    public var folderName: String {
        switch self {
        case .baseEn: "openai_whisper-base.en"
        case .smallEn: "openai_whisper-small.en"
        case .largeV3Turbo: "openai_whisper-large-v3-v20240930_turbo"
        }
    }
}

/// Remembers which models finished downloading, so launches after the first work offline.
public struct WhisperModelStore: Sendable {
    public let base: URL

    public init(base: URL = .applicationSupportDirectory.appending(path: "RambleFlow/Models")) { self.base = base }

    private func marker(_ model: WhisperModel) -> URL { base.appending(path: ".\(model.folderName).path") }

    /// The local folder, if the download completed and still exists.
    public func installedFolder(for model: WhisperModel) -> URL? {
        guard let path = try? String(contentsOf: marker(model), encoding: .utf8),
              FileManager.default.fileExists(atPath: path) else { return nil }
        return URL(filePath: path)
    }

    public func markInstalled(_ model: WhisperModel, at folder: URL) throws {
        try FileManager.default.createDirectory(at: base, withIntermediateDirectories: true)
        try folder.path(percentEncoded: false).write(to: marker(model), atomically: true, encoding: .utf8)
    }

    public func forget(_ model: WhisperModel) { try? FileManager.default.removeItem(at: marker(model)) }
}
