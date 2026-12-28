import Foundation
import Observation

/// The app's single source of truth: what is listening, and what we are busy
/// stopping. Scanning happens off the main actor; only the result comes back.
@MainActor
@Observable
final class ScanEngine {
    private(set) var servers: [ServerProcess] = []
    private(set) var isRefreshing = false
    /// Servers with a kill in flight, so their row can show progress.
    private(set) var stopping: Set<String> = []
    private(set) var errorMessage: String?

    /// While the panel is open we poll often enough to feel live; in the
    /// background we only need the menu bar count to stay roughly honest.
    private let foregroundInterval: Duration = .seconds(2)
    private let backgroundInterval: Duration = .seconds(10)

    private var isPanelOpen = false
    private var pollTask: Task<Void, Never>?
    private var errorTask: Task<Void, Never>?

    init() {
        startPolling()
        // So the menu bar icon is right immediately, not after the first tick.
        Task { [weak self] in await self?.refresh() }
    }

    // MARK: - Lifecycle

    func panelAppeared() {
        isPanelOpen = true
        startPolling()
        Task { await refresh() }
    }

    func panelDisappeared() {
        isPanelOpen = false
        errorMessage = nil
        startPolling()
    }

    private func startPolling() {
        pollTask?.cancel()
        let interval = isPanelOpen ? foregroundInterval : backgroundInterval
        pollTask = Task { [weak self] in
            while !Task.isCancelled {
                try? await Task.sleep(for: interval)
                guard !Task.isCancelled else { return }
                await self?.refresh()
            }
        }
    }

    // MARK: - Scanning

    func refresh() async {
        guard !isRefreshing else { return }
        isRefreshing = true
        defer { isRefreshing = false }

        let scanned = await Task.detached(priority: .utility) { PortScanner.scan() }.value
        guard scanned != servers else { return }
        servers = scanned
    }

    /// Refresh with a visible minimum duration, so the manual button reads as a
    /// deliberate action rather than a flicker.
    func refreshFromUserAction() async {
        async let scan: Void = refresh()
        async let delay: Void? = try? await Task.sleep(for: .milliseconds(350))
        _ = await (scan, delay)
    }

    // MARK: - Stopping

    func stop(_ server: ServerProcess) async {
        guard !stopping.contains(server.id) else { return }
        stopping.insert(server.id)
        defer { stopping.remove(server.id) }

        do {
            try await ProcessTerminator.terminate(server)
            servers.removeAll { $0.id == server.id }
        } catch {
            present(error: error.localizedDescription)
        }
        await refresh()
    }

    private func present(error message: String) {
        errorMessage = message
        errorTask?.cancel()
        errorTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(5))
            guard !Task.isCancelled else { return }
            self?.errorMessage = nil
        }
    }
}
