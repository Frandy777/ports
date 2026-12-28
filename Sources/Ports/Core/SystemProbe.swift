import Foundation

/// Minimal wrapper around the BSD tools we shell out to. Everything here runs
/// off the main actor and returns plain values.
enum Shell {
    static func run(_ launchPath: String, _ arguments: [String]) -> String {
        guard FileManager.default.isExecutableFile(atPath: launchPath) else { return "" }
        let process = Process()
        process.executableURL = URL(fileURLWithPath: launchPath)
        process.arguments = arguments
        let output = Pipe()
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        process.standardInput = FileHandle.nullDevice
        do { try process.run() } catch { return "" }
        // Drain before waiting: a full pipe buffer would otherwise deadlock us.
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return String(decoding: data, as: UTF8.self)
    }
}

/// A row from `ps`, keyed by pid.
struct ProcInfo: Sendable {
    var pid: Int32
    var ppid: Int32
    var uptime: TimeInterval
    var command: String

    /// Basename of argv[0]. Good enough for `node`, `python3.12`, `redis-server`.
    var executable: String {
        let head = command.split(separator: " ", maxSplits: 1).first.map(String.init) ?? command
        return (head as NSString).lastPathComponent
    }
}

/// A listening TCP socket as reported by `lsof`.
struct ListeningSocket: Sendable {
    var pid: Int32
    var port: Int
    var address: String
}

enum SystemProbe {
    // MARK: - ps

    /// Full process table, keyed by pid.
    static func processTable() -> [Int32: ProcInfo] {
        let output = Shell.run("/bin/ps", ["-Axww", "-o", "pid=,ppid=,etime=,command="])
        var table: [Int32: ProcInfo] = [:]
        table.reserveCapacity(512)

        for line in output.split(separator: "\n", omittingEmptySubsequences: true) {
            var scanner = line.drop(while: { $0 == " " })
            guard let pid = takeField(&scanner).flatMap({ Int32($0) }),
                  let ppid = takeField(&scanner).flatMap({ Int32($0) }),
                  let etime = takeField(&scanner)
            else { continue }
            let command = String(scanner.drop(while: { $0 == " " }))
            guard !command.isEmpty else { continue }
            table[pid] = ProcInfo(pid: pid, ppid: ppid, uptime: parseETime(etime), command: command)
        }
        return table
    }

    private static func takeField(_ slice: inout Substring) -> String? {
        slice = slice.drop(while: { $0 == " " })
        guard let end = slice.firstIndex(of: " ") else { return nil }
        defer { slice = slice[end...] }
        return String(slice[..<end])
    }

    /// `ps` prints elapsed time as `[[dd-]hh:]mm:ss`.
    static func parseETime(_ value: String) -> TimeInterval {
        var days = 0
        var rest = Substring(value)
        if let dash = rest.firstIndex(of: "-") {
            days = Int(rest[..<dash]) ?? 0
            rest = rest[rest.index(after: dash)...]
        }
        let parts = rest.split(separator: ":").compactMap { Int($0) }
        var seconds = 0
        for part in parts { seconds = seconds * 60 + part }
        return TimeInterval(days * 86_400 + seconds)
    }

    // MARK: - lsof

    /// Every TCP socket in the LISTEN state, across all users we can see.
    static func listeningSockets() -> [ListeningSocket] {
        let output = Shell.run("/usr/sbin/lsof", ["-nP", "-w", "-iTCP", "-sTCP:LISTEN", "-F", "pn"])
        var sockets: [ListeningSocket] = []
        var currentPID: Int32?

        for line in output.split(separator: "\n") {
            guard let tag = line.first else { continue }
            let value = line.dropFirst()
            switch tag {
            case "p":
                currentPID = Int32(value)
            case "n":
                guard let pid = currentPID,
                      let (address, port) = splitEndpoint(String(value))
                else { continue }
                sockets.append(ListeningSocket(pid: pid, port: port, address: address))
            default:
                continue
            }
        }
        return sockets
    }

    /// Splits `127.0.0.1:3000`, `*:8080` or `[::1]:5173` into address and port.
    static func splitEndpoint(_ endpoint: String) -> (address: String, port: Int)? {
        guard let colon = endpoint.lastIndex(of: ":"), let port = Int(endpoint[endpoint.index(after: colon)...]) else {
            return nil
        }
        var address = String(endpoint[..<colon])
        if address.hasPrefix("["), address.hasSuffix("]") {
            address = String(address.dropFirst().dropLast())
        }
        return (address, port)
    }

    /// Working directory per pid. Processes owned by another user are skipped
    /// silently — we simply show less detail for those rows.
    static func workingDirectories(for pids: [Int32]) -> [Int32: String] {
        guard !pids.isEmpty else { return [:] }
        let list = pids.map(String.init).joined(separator: ",")
        let output = Shell.run("/usr/sbin/lsof", ["-a", "-d", "cwd", "-p", list, "-w", "-F", "pn"])
        var directories: [Int32: String] = [:]
        var currentPID: Int32?

        for line in output.split(separator: "\n") {
            guard let tag = line.first else { continue }
            let value = line.dropFirst()
            if tag == "p" {
                currentPID = Int32(value)
            } else if tag == "n", let pid = currentPID, value.hasPrefix("/") {
                directories[pid] = String(value)
            }
        }
        return directories
    }
}
