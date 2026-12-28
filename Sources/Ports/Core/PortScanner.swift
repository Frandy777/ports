import Foundation

/// Builds the list of development servers currently listening on this machine.
///
/// A Mac has dozens of listening sockets at any moment, almost all of them
/// system daemons. `PortScanner` keeps a socket only when it can tell a
/// developer story about it: a recognised framework, a language runtime, or a
/// port that is conventionally a dev port.
enum PortScanner {

    static func scan() -> [ServerProcess] {
        let sockets = SystemProbe.listeningSockets()
        guard !sockets.isEmpty else { return [] }

        let processes = SystemProbe.processTable()
        let candidatePIDs = Set(sockets.map(\.pid)).sorted()
        let directories = SystemProbe.workingDirectories(for: candidatePIDs)

        // The same socket is reported once per file descriptor and once per
        // address family, so collapse to one entry per (pid, port).
        var unique: [Int32: [Int: ListeningSocket]] = [:]
        for socket in sockets {
            let existing = unique[socket.pid]?[socket.port]
            if let existing, rank(existing.address) <= rank(socket.address) { continue }
            unique[socket.pid, default: [:]][socket.port] = socket
        }

        var servers: [ServerProcess] = []
        for (pid, portMap) in unique {
            guard let process = processes[pid], !isNoise(process.command) else { continue }

            let directory = directories[pid]
            let framework = FrameworkDetector.detect(command: process.command, workingDirectory: directory)

            // A process holding a fistful of anonymous ports is a background
            // service, not something you are developing against.
            if framework == .unknown, portMap.count > 8 { continue }

            let label = label(directory: directory, framework: framework, process: process)
            for port in primaryPorts(of: portMap.keys, framework: framework) {
                guard let socket = portMap[port] else { continue }
                guard isDevelopmentRelevant(framework: framework, port: port, process: process) else { continue }
                servers.append(
                    ServerProcess(
                        pid: pid,
                        port: port,
                        bindAddress: socket.address,
                        framework: framework,
                        workingDirectory: directory,
                        label: label,
                        executable: process.executable,
                        commandLine: process.command,
                        uptime: process.uptime
                    )
                )
            }
        }

        return servers.sorted { ($0.port, $0.pid) < ($1.port, $1.pid) }
    }

    /// A dev server usually opens more than one socket: Vite adds an HMR
    /// channel on a random high port, Node adds the debugger on 9229. Those are
    /// plumbing, not something you would ever open or kill on purpose, so when a
    /// process has several ports we keep the ones a human would recognise.
    private static func primaryPorts(of ports: some Collection<Int>, framework: Framework) -> [Int] {
        guard ports.count > 1 else { return Array(ports) }
        // Docker publishes every container port from one process; all are real.
        guard framework != .docker else { return ports.sorted() }

        let meaningful = ports.filter { $0 != nodeInspectorPort }
        let conventional = meaningful.filter(conventionalDevPorts.contains)
        if !conventional.isEmpty { return conventional.sorted() }
        return meaningful.min().map { [$0] } ?? ports.sorted()
    }

    private static let nodeInspectorPort = 9229

    // MARK: - Presentation

    private static func label(directory: String?, framework: Framework, process: ProcInfo) -> String {
        if let directory, directory != "/", directory != NSHomeDirectory() {
            let name = (directory as NSString).lastPathComponent
            if !name.isEmpty { return name }
        }
        return framework == .unknown ? process.executable : framework.displayName
    }

    /// Prefer the most useful bind address when a process listens on several.
    private static func rank(_ address: String) -> Int {
        switch address {
        case "*", "0.0.0.0", "::": 0
        case "127.0.0.1", "::1": 1
        default: 2
        }
    }

    // MARK: - Filtering

    /// Ports developers reach for by convention. Anything here survives even
    /// when we cannot name the framework behind it.
    private static let conventionalDevPorts: Set<Int> = {
        var ports: Set<Int> = [
            1234, 1337, 3306, 4000, 4200, 4321, 4322, 5432, 6006, 6379, 7777,
            8888, 9000, 9090, 27017, 54321,
        ]
        ports.formUnion(3000...3010)
        ports.formUnion(5173...5180)
        ports.formUnion(8000...8010)
        ports.formUnion(8080...8090)
        return ports
    }()

    private static let runtimeExecutables: Set<String> = [
        "node", "bun", "deno", "ruby", "php", "java", "dotnet", "cargo", "air", "elixir", "beam.smp",
    ]

    private static func isDevelopmentRelevant(framework: Framework, port: Int, process: ProcInfo) -> Bool {
        if framework != .unknown { return true }
        let executable = process.executable.lowercased()
        if runtimeExecutables.contains(executable) { return true }
        if executable.hasPrefix("python") { return true }
        return conventionalDevPorts.contains(port)
    }

    /// System daemons, consumer apps and editor helper processes. These listen
    /// on ports constantly and are never what the user is looking for.
    private static let noisePathPrefixes = [
        "/system/", "/usr/libexec/", "/sbin/", "/library/apple/", "/library/privileged helper tools/",
    ]

    private static let noiseTokens = [
        "com.apple.", "controlcenter", "rapportd", "sharingd", "airplay", "identityservicesd",
        "mdnsresponder", "netbiosd", "screensharing", "remoted", "launchd", "cupsd", "sshd",
        // Editors: their language servers and helpers are not the app you are building.
        ".vscode/extensions", ".vscode-server", "visual studio code.app", "cursor.app/contents",
        ".cursor/extensions", "code helper", "cursor helper", "antigravity.app/contents",
        "jetbrains", "/contents/frameworks/",
        // Consumer software.
        "google chrome", "firefox", "safari", "arc.app", "/spotify", "dropbox", "google drive",
        "creative cloud", "adobe", "slack.app", "zoom.us", "microsoft teams", "onedrive", "steam",
        "whatsapp", "telegram", "wechat", "qq.app", "iina", "vlc", "transmission", "qbittorrent", "plex",
        "logi options", "elgato", "obs.app", "parallels", "vmware", "tailscaled", "1password",
    ]

    private static func isNoise(_ command: String) -> Bool {
        let haystack = command.lowercased()
        if noisePathPrefixes.contains(where: haystack.hasPrefix) { return true }
        return noiseTokens.contains(where: haystack.contains)
    }
}
