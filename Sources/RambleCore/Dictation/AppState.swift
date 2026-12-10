import Combine

/// What the UI shows. Derived from independent facts so they can't contradict each other.
@MainActor
public final class AppState: ObservableObject {
    public enum ModelState: Equatable { case loading, ready, failed(String) }

    public enum Status: Equatable {
        case needsPermission, loadingModel, idle, recording, processing
        case error(String)
    }

    @Published public var modelState = ModelState.loading
    @Published public var hasAccessibility = false
    @Published public var hasMicrophone = false
    @Published public var isRecording = false
    @Published public var pendingJobs = 0
    @Published public var lastError: String?

    public init() {}

    public var status: Status {
        if isRecording { return .recording }
        if pendingJobs > 0 { return .processing }
        if !hasAccessibility || !hasMicrophone { return .needsPermission }
        switch modelState {
        case .loading: return .loadingModel
        case let .failed(message): return .error(message)
        case .ready: break
        }
        if let lastError { return .error(lastError) }
        return .idle
    }
}
