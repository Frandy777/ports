import Foundation

/// One listening socket, resolved to the thing a developer actually thinks about:
/// "the Next.js server for `my-shop` on :3000".
struct ServerProcess: Identifiable, Hashable, Sendable {
    var pid: Int32
    var port: Int
    /// Bind address as reported by lsof (`*`, `127.0.0.1`, `::1`, a LAN IP…).
    var bindAddress: String
    var framework: Framework
    /// Working directory of the process, when we are allowed to read it.
    var workingDirectory: String?
    /// Name shown as the row title — the project folder, falling back to the process.
    var label: String
    /// Executable name, e.g. `node`, `python3.12`, `main`.
    var executable: String
    /// Full argv, kept for the tooltip and for debugging odd detections.
    var commandLine: String
    /// Elapsed run time in seconds, from `ps -o etime`.
    var uptime: TimeInterval

    var id: String { "\(pid):\(port)" }

    var category: ServerCategory { framework.category }

    /// The address a browser should actually open. Wildcard and IPv6-any binds
    /// are reachable on localhost.
    var url: URL? {
        let host: String
        switch bindAddress {
        case "*", "::", "0.0.0.0", "[::]": host = "localhost"
        case "::1", "[::1]": host = "localhost"
        default: host = bindAddress
        }
        return URL(string: "http://\(host):\(port)")
    }

    /// Subtitle line: framework, plus how long it has been up.
    var detail: String {
        var parts = [framework.displayName]
        if framework == .unknown { parts = [executable] }
        parts.append(Self.formatUptime(uptime))
        return parts.joined(separator: " · ")
    }

    /// Coarse and short — the row has one line for it. Zero components are
    /// dropped, so a server up for exactly nine days reads "9d", not "9d 0h".
    static func formatUptime(_ seconds: TimeInterval) -> String {
        let total = max(Int(seconds), 0)
        if total < 60 { return "\(total)s" }
        let minutes = total / 60
        if minutes < 60 { return "\(minutes)m" }
        let hours = minutes / 60
        if hours < 24 {
            let trailing = minutes % 60
            return trailing == 0 || hours >= 10 ? "\(hours)h" : "\(hours)h \(trailing)m"
        }
        let days = hours / 24
        let trailing = hours % 24
        return trailing == 0 ? "\(days)d" : "\(days)d \(trailing)h"
    }
}
