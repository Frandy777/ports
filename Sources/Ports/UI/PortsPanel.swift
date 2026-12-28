import AppKit
import ServiceManagement
import SwiftUI

/// The whole interface: a header, the running servers, and a thin footer.
///
/// Every control here is a stock SwiftUI one, and every font is one of the
/// macOS built-in text styles, so the panel picks up the system's own metrics
/// and its accessibility settings. The app is linked against the macOS 26 SDK,
/// so the system dresses the controls in Liquid Glass on its own — asking for
/// glass explicitly would only pin the look to one OS version.
struct PortsPanel: View {
    @Environment(ScanEngine.self) private var engine
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let rowSpacing: CGFloat = 2
    private static let sectionHeaderHeight: CGFloat = 22
    private static let sectionDividerHeight: CGFloat = 9
    /// Roughly eight rows; past that the list scrolls.
    private static let maxListHeight: CGFloat = 372

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()

            if engine.servers.isEmpty {
                emptyState
            } else {
                list
            }

            if let message = engine.errorMessage {
                errorBanner(message)
            }

            Divider()
            footer
        }
        .frame(width: 322)
        .animation(motion, value: engine.servers)
        .animation(motion, value: engine.errorMessage)
        .onAppear { engine.panelAppeared() }
        .onDisappear { engine.panelDisappeared() }
    }

    /// Nil when Reduce Motion is on, which turns every animation below into a
    /// straight cut.
    private var motion: Animation? {
        reduceMotion ? nil : .smooth(duration: 0.22)
    }

    // MARK: - Header

    @State private var refreshAngle: Double = 0

    private var header: some View {
        HStack(spacing: 6) {
            Text("Ports")
                .font(.headline)

            if !engine.servers.isEmpty {
                countBadge
            }

            Spacer(minLength: 8)

            Button {
                if !reduceMotion {
                    withAnimation(.easeInOut(duration: 0.6)) { refreshAngle += 360 }
                }
                Task { await engine.refreshFromUserAction() }
            } label: {
                Label("Scan Again", systemImage: "arrow.clockwise")
                    .labelStyle(.iconOnly)
                    .rotationEffect(.degrees(refreshAngle))
            }
            .buttonStyle(.panelControl)
            .help("Scan again")
        }
        .padding(.leading, Metrics.margin)
        .padding(.trailing, Metrics.barPadding)
        .padding(.vertical, 7)
    }

    private var countBadge: some View {
        Text(engine.servers.count, format: .number)
            .font(.caption.weight(.semibold))
            .monospacedDigit()
            .foregroundStyle(.secondary)
            .padding(.horizontal, 6)
            .padding(.vertical, 1)
            .background(.quaternary, in: .capsule)
            .contentTransition(.numericText())
            .accessibilityLabel("\(engine.servers.count) running")
    }

    // MARK: - List

    private struct SectionGroup: Identifiable {
        let category: ServerCategory
        let servers: [ServerProcess]
        var id: ServerCategory { category }
    }

    private var sections: [SectionGroup] {
        ServerCategory.allCases.compactMap { category in
            let matching = engine.servers.filter { $0.category == category }
            return matching.isEmpty ? nil : SectionGroup(category: category, servers: matching)
        }
    }

    private var listHeight: CGFloat {
        let groups = sections
        var content = Metrics.listInset * 2
        for (index, group) in groups.enumerated() {
            if index > 0 { content += Self.sectionDividerHeight }
            content += Self.sectionHeaderHeight
            let count = CGFloat(group.servers.count)
            content += count * ServerRow.height + count * Self.rowSpacing
        }
        return min(content, Self.maxListHeight)
    }

    private var list: some View {
        let groups = sections
        return ScrollView {
            LazyVStack(alignment: .leading, spacing: 0) {
                ForEach(Array(groups.enumerated()), id: \.element.id) { index, group in
                    if index > 0 {
                        Divider()
                            .padding(.horizontal, Metrics.rowPadding)
                            .padding(.vertical, 4)
                    }

                    sectionHeader(group.category.title, count: group.servers.count)

                    ForEach(group.servers) { server in
                        ServerRow(
                            server: server,
                            isStopping: engine.stopping.contains(server.id),
                            onStop: { Task { await engine.stop(server) } }
                        )
                        .padding(.top, Self.rowSpacing)
                        .transition(reduceMotion ? .opacity : .opacity.combined(with: .offset(y: -4)))
                    }
                }
            }
            .padding(Metrics.listInset)
        }
        .frame(height: listHeight)
        .scrollBounceBehavior(.basedOnSize)
        .accessibilityLabel("Running servers")
    }

    private func sectionHeader(_ title: String, count: Int) -> some View {
        HStack(spacing: 5) {
            Text(title)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
            Text(count, format: .number)
                .font(.caption2.weight(.medium))
                .monospacedDigit()
                .foregroundStyle(.tertiary)
                .contentTransition(.numericText())
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Metrics.rowPadding)
        .frame(height: Self.sectionHeaderHeight)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    // MARK: - Empty state

    private var emptyState: some View {
        VStack(spacing: 4) {
            Image(nsImage: MenuBarIcon.idle)
                .resizable()
                .renderingMode(.template)
                .scaledToFit()
                .frame(width: 26, height: 26)
                .foregroundStyle(.tertiary)
            Text("No Dev Servers Running")
                .font(.body.weight(.medium))
            Text("Start one and it shows up here.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, Metrics.margin)
        .padding(.vertical, 28)
        .accessibilityElement(children: .combine)
    }

    // MARK: - Error

    /// A warning symbol carries the meaning alongside the colour, so the banner
    /// still reads for anyone who cannot separate the red.
    private func errorBanner(_ message: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: "exclamationmark.triangle.fill")
                .font(.caption)
                .foregroundStyle(.red)
            Text(message)
                .font(.subheadline)
                .foregroundStyle(.primary)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, Metrics.margin)
        .padding(.vertical, 7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.red.opacity(0.12))
        .transition(.opacity)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Error: \(message)")
    }

    // MARK: - Footer

    private var footer: some View {
        HStack(spacing: 0) {
            Menu {
                Toggle("Launch at Login", isOn: launchAtLoginBinding)
                Divider()
                Button("About Ports") {
                    NSApp.activate(ignoringOtherApps: true)
                    NSApp.orderFrontStandardAboutPanel(nil)
                }
            } label: {
                Label("Settings", systemImage: "gearshape")
                    .labelStyle(.iconOnly)
            }
            .menuStyle(.button)
            .buttonStyle(.panelControl)
            .menuIndicator(.hidden)
            .fixedSize()
            .help("Settings")

            Spacer()

            Button("Quit") { NSApp.terminate(nil) }
                .buttonStyle(.panelControl)
                .keyboardShortcut("q", modifiers: .command)
        }
        .font(.subheadline)
        .padding(.horizontal, Metrics.barPadding)
        .padding(.vertical, 6)
    }

    private var launchAtLoginBinding: Binding<Bool> {
        Binding(
            get: { LoginItem.isEnabled },
            set: { LoginItem.setEnabled($0) }
        )
    }
}

/// Start at login, via the modern `SMAppService` registration.
enum LoginItem {
    static var isEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    static func setEnabled(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            NSLog("Ports: could not update login item — \(error.localizedDescription)")
        }
    }
}
