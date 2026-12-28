import Darwin
import Foundation

/// Stops a dev server the way you would in a terminal: SIGTERM first, SIGKILL
/// only for whatever refuses to leave.
///
/// A dev server is rarely a single process. `npm run dev` sits above the real
/// server, and the server itself often forks workers. Signalling only the
/// listening pid leaves the wrapper behind, holding the terminal hostage — so
/// we walk up through known wrappers, then back down through their children.
enum ProcessTerminator {

    enum Failure: LocalizedError {
        case notPermitted(String)
        case alreadyGone
        case survived(String)

        var errorDescription: String? {
            switch self {
            case .notPermitted(let name): "Can't stop \(name) — it belongs to another user."
            case .alreadyGone: "That process had already exited."
            case .survived(let name): "\(name) is still running."
            }
        }
    }

    /// Command fragments that mean "this parent exists only to run the server".
    ///
    /// Deliberately excludes multi-process supervisors like `turbo`,
    /// `concurrently` and `foreman`: climbing into one of those would take down
    /// the sibling servers it is also running, which is never what the ✕ on a
    /// single row should mean.
    private static let wrapperTokens = [
        "npm", "pnpm", "yarn", "bun run", "npx", "nodemon", "watchexec", "air",
        "cargo run", "poetry run", "uv run", "pdm run", "rye run", "bundle exec",
    ]

    /// Anything that owns a session rather than the server. The walk stops here.
    private static let sessionOwners: Set<String> = [
        "zsh", "bash", "sh", "fish", "dash", "csh", "tcsh", "nu", "login", "tmux",
        "tmux: server", "screen", "sshd", "launchd", "terminal", "iterm2", "warp",
        "alacritty", "kitty", "wezterm", "ghostty", "code", "cursor", "electron",
    ]

    static func terminate(_ server: ServerProcess) async throws {
        let table = SystemProbe.processTable()
        guard table[server.pid] != nil else { throw Failure.alreadyGone }

        let root = wrapperRoot(of: server.pid, in: table)
        // Deepest first, so a supervisor does not restart a child we just killed.
        let targets = Array(family(of: root, in: table).reversed())

        var permissionDenied = false
        for pid in targets where kill(pid, SIGTERM) != 0 {
            if errno == EPERM { permissionDenied = true }
        }
        if permissionDenied, isAlive(server.pid) { throw Failure.notPermitted(server.label) }

        // Give it a moment to shut down cleanly before escalating.
        for _ in 0..<12 {
            try? await Task.sleep(nanoseconds: 150_000_000)
            if !isAlive(server.pid) { return }
        }

        for pid in targets where isAlive(pid) { _ = kill(pid, SIGKILL) }

        try? await Task.sleep(nanoseconds: 250_000_000)
        if isAlive(server.pid) { throw Failure.survived(server.label) }
    }

    // MARK: -

    static func isAlive(_ pid: Int32) -> Bool {
        // EPERM means the process exists but belongs to someone else.
        kill(pid, 0) == 0 || errno == EPERM
    }

    /// Climbs to the outermost wrapper still responsible for this server.
    private static func wrapperRoot(of pid: Int32, in table: [Int32: ProcInfo]) -> Int32 {
        var root = pid
        var current = pid

        while let process = table[current], process.ppid > 1, let parent = table[process.ppid] {
            let name = parent.executable.lowercased()
            guard !sessionOwners.contains(name) else { break }
            let haystack = parent.command.lowercased()
            guard wrapperTokens.contains(where: haystack.contains) else { break }
            root = parent.pid
            current = parent.pid
        }
        return root
    }

    /// The root plus every descendant, breadth-first (so parents come first).
    private static func family(of root: Int32, in table: [Int32: ProcInfo]) -> [Int32] {
        var childrenByParent: [Int32: [Int32]] = [:]
        for process in table.values { childrenByParent[process.ppid, default: []].append(process.pid) }

        var ordered: [Int32] = []
        var queue = [root]
        var seen: Set<Int32> = [root]

        while let pid = queue.first {
            queue.removeFirst()
            ordered.append(pid)
            for child in childrenByParent[pid] ?? [] where seen.insert(child).inserted {
                queue.append(child)
            }
        }
        return ordered
    }
}
