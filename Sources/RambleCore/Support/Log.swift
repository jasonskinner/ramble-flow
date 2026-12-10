import os

/// View with `make logs`. Never log transcript text: dictations can be private.
public enum Log {
    private static let subsystem = "com.jasonskinner.ramble-flow"
    public static let app = Logger(subsystem: subsystem, category: "app")
    public static let hotkey = Logger(subsystem: subsystem, category: "hotkey")
    public static let audio = Logger(subsystem: subsystem, category: "audio")
    public static let engine = Logger(subsystem: subsystem, category: "engine")
    public static let timing = Logger(subsystem: subsystem, category: "timing")
}
