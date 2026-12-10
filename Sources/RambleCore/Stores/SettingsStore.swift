import Foundation

/// User preferences. API keys never go here; they belong in the Keychain.
public struct SettingsStore {
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    /// Any of these starts a dictation. Both by default: right Option on a Mac keyboard, and the
    /// right Alt key of a PC keyboard that Karabiner remaps to right Command.
    public static let defaultHotkeys: Set<ModifierKey> = [.rightOption, .rightCommand]

    public var hotkeys: Set<ModifierKey> {
        get {
            let saved = (defaults.array(forKey: "hotkeys") as? [Int] ?? []).compactMap(ModifierKey.init)
            return saved.isEmpty ? Self.defaultHotkeys : Set(saved)
        }
        nonmutating set { defaults.set(newValue.map(\.rawValue).sorted(), forKey: "hotkeys") }
    }

    public var whisperModel: WhisperModel {
        get { defaults.string(forKey: "whisperModel").flatMap(WhisperModel.init) ?? .baseEn }
        nonmutating set { defaults.set(newValue.rawValue, forKey: "whisperModel") }
    }
}
