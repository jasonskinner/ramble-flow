import AppKit
import RambleCore
import SwiftUI

@main
struct RambleFlowApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate

    var body: some Scene {
        MenuBarExtra {
            MenuContent(state: delegate.state, retryModel: delegate.loadModel)
        } label: {
            MenuIcon(state: delegate.state)
        }
    }
}

struct MenuIcon: View {
    @ObservedObject var state: AppState

    var body: some View {
        Image(systemName: symbol).accessibilityLabel("Ramble Flow")
    }

    private var symbol: String {
        switch state.status {
        case .idle: "waveform"
        case .recording: "mic.fill"
        case .processing: "ellipsis.circle"
        case .loadingModel: "arrow.down.circle"
        case .needsPermission, .error: "exclamationmark.triangle"
        }
    }
}

struct MenuContent: View {
    @ObservedObject var state: AppState
    let retryModel: () -> Void

    var body: some View {
        Text(statusText)
        if !state.hasMicrophone {
            Button("Grant Microphone Access…") { NSWorkspace.shared.open(Permissions.Pane.microphone.url) }
        }
        if !state.hasAccessibility {
            Button("Grant Accessibility Access…") { NSWorkspace.shared.open(Permissions.Pane.accessibility.url) }
        }
        if case .failed = state.modelState {
            Button("Retry Loading Model", action: retryModel)
        }
        Divider()
        Button("Quit Ramble Flow") { NSApp.terminate(nil) }.keyboardShortcut("q")
    }

    private var statusText: String {
        switch state.status {
        case .idle: "Ready: hold the dictation key to speak"
        case .recording: "Recording…"
        case .processing: "Transcribing…"
        case .loadingModel: "Loading speech model…"
        case .needsPermission: "Permissions needed"
        case let .error(message): message
        }
    }
}
