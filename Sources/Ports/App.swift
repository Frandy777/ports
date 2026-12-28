import SwiftUI

@main
struct PortsApp: App {
    @State private var engine = ScanEngine()

    init() {
        // `Ports --scan` prints what the scanner sees and exits. Handy when a
        // server shows up under the wrong framework and you want the raw argv.
        if CommandLine.arguments.contains("--scan") {
            for server in PortScanner.scan() {
                print("\(server.port)\t\(server.category.rawValue)\t\(server.framework.rawValue)\t\(server.label)\tpid \(server.pid)\t\(server.commandLine)")
            }
            exit(0)
        }
    }

    var body: some Scene {
        MenuBarExtra {
            PortsPanel()
                .environment(engine)
        } label: {
            Image(nsImage: MenuBarIcon.image(active: !engine.servers.isEmpty))
        }
        .menuBarExtraStyle(.window)
    }
}
