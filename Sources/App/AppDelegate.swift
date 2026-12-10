import AppKit
import RambleCore

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let state = AppState()

    private let settings = SettingsStore()
    private lazy var hotkeys = HotkeyManager(hotkeys: settings.hotkeys)
    private lazy var controller = DictationController(
        state: state,
        recorder: AudioRecorder(),
        engine: LocalWhisperEngine(model: settings.whisperModel),
        inserter: TextInserter()
    )

    func applicationDidFinishLaunching(_: Notification) {
        hotkeys.onAction = { [controller] action in
            MainActor.assumeIsolated { controller.handle(action) }
        }
        loadModel()
        Task {
            _ = await Permissions.requestMicrophone()
            Permissions.promptForAccessibility()
            await watchPermissions()
        }
    }

    func loadModel() {
        Task { await controller.loadModel() }
    }

    /// macOS doesn't announce permission changes, so poll.
    private func watchPermissions() async {
        var listening = false
        while !Task.isCancelled {
            let microphone = Permissions.hasMicrophone
            let accessibility = Permissions.hasAccessibility
            if state.hasMicrophone != microphone { state.hasMicrophone = microphone }
            if accessibility, !listening {
                listening = hotkeys.start()
                Log.hotkey.info("Hotkey listener started: \(listening)")
            }
            let working = accessibility && listening
            if state.hasAccessibility != working { state.hasAccessibility = working }
            try? await Task.sleep(for: .seconds(working && microphone ? 5 : 1))
        }
    }
}
