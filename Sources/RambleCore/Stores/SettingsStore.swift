import Foundation

/// User preferences. API keys never go here; they belong in the Keychain.
public struct SettingsStore {
    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) { self.defaults = defaults }

    public var hotkey: ModifierKey {
        get { (defaults.object(forKey: "hotkey") as? Int).flatMap(ModifierKey.init) ?? .rightOption }
        nonmutating set { defaults.set(newValue.rawValue, forKey: "hotkey") }
    }

    public var whisperModel: WhisperModel {
        get { defaults.string(forKey: "whisperModel").flatMap(WhisperModel.init) ?? .baseEn }
        nonmutating set { defaults.set(newValue.rawValue, forKey: "whisperModel") }
    }
}
