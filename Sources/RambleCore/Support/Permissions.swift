import ApplicationServices
import AVFoundation

public enum Permissions {
    public static var hasAccessibility: Bool { AXIsProcessTrusted() }

    /// Shows the system prompt if the app isn't trusted yet.
    @discardableResult
    public static func promptForAccessibility() -> Bool {
        let key = kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String
        return AXIsProcessTrustedWithOptions([key: true] as CFDictionary)
    }

    public static var hasMicrophone: Bool {
        AVCaptureDevice.authorizationStatus(for: .audio) == .authorized
    }

    public static func requestMicrophone() async -> Bool {
        await AVCaptureDevice.requestAccess(for: .audio)
    }

    public enum Pane: String {
        case accessibility = "Privacy_Accessibility"
        case microphone = "Privacy_Microphone"

        public var url: URL {
            URL(string: "x-apple.systempreferences:com.apple.preference.security?\(rawValue)")!
        }
    }
}
