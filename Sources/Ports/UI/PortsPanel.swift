import AppKit
import ServiceManagement
import SwiftUI

/// The whole interface: the running servers and a thin footer.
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
    private static let sectionSpacing: CGFloat = 8
    /// Breathing room below the menu bar and above the Dock / screen edge so
    /// the panel stays comfortably inside `NSScreen.visibleFrame`.
    private static let screenVerticalMargin: CGFloat = 24

    @State private var screenVisibleHeight: CGFloat = WindowScreenObserver.fallbackVisibleHeight
    @State private var chromeHeight: CGFloat = 33

    var body: some View {
        VStack(spacing: 0) {
            if engine.servers.isEmpty {
                emptyState
            } else {
                list
            }

            VStack(spacing: 0) {
                if let message = engine.errorMessage {
                    errorBanner(message)
                }

                Divider()
                    .padding(.horizontal, Metrics.margin)
                footer
            }
            .onGeometryChange(for: CGFloat.self) { proxy in
                proxy.size.height
            } action: { height in
                chromeHeight = height
            }
        }
        .frame(width: 322)
        .background(
            WindowScreenObserver { height in
                screenVisibleHeight = height
            }
        )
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

    private var maxListHeight: CGFloat {
        max(120, screenVisibleHeight - Self.screenVerticalMargin - chromeHeight)
    }

    private func rowsHeight(for group: SectionGroup) -> CGFloat {
        CGFloat(group.servers.count) * (ServerRow.height + Self.rowSpacing)
    }

    /// Distributes `budget` vertically across sections using water-filling:
    /// sections that fit within their fair share keep their full height, and
    /// leftover space flows to larger sections, which then scroll internally.
    static func allocateSectionHeights(demands: [CGFloat], budget: CGFloat) -> [CGFloat] {
        let available = max(budget, 0)
        let totalDemand = demands.reduce(0, +)
        guard totalDemand > available else { return demands }

        var allocated = Array(repeating: CGFloat(0), count: demands.count)
        var remainingBudget = available
        var remainingIndices = Array(demands.indices)

        while !remainingIndices.isEmpty {
            let fairShare = remainingBudget / CGFloat(remainingIndices.count)
            let fitting = remainingIndices.filter { demands[$0] <= fairShare }

            if fitting.isEmpty {
                let share = floor(fairShare)
                for index in remainingIndices {
                    allocated[index] = share
                }
                break
            }

            for index in fitting {
                allocated[index] = demands[index]
                remainingBudget -= demands[index]
            }
            remainingIndices.removeAll { demands[$0] <= fairShare }
        }

        return allocated
    }

    private var list: some View {
        let groups = sections
        let fixedOverhead = Metrics.listInset * 2
            + CGFloat(max(groups.count - 1, 0)) * Self.sectionSpacing
            + CGFloat(groups.count) * Self.sectionHeaderHeight
        let demands = groups.map(rowsHeight(for:))
        let allocatedHeights = Self.allocateSectionHeights(
            demands: demands,
            budget: maxListHeight - fixedOverhead
        )

        return VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(groups.enumerated()), id: \.element.id) { index, group in
                let naturalHeight = demands[index]
                let allocatedHeight = allocatedHeights[index]
                let needsScroll = allocatedHeight < naturalHeight

                sectionHeader(group.category.title, count: group.servers.count)
                    .padding(.top, index > 0 ? Self.sectionSpacing : 0)

                ScrollView(.vertical) {
                    LazyVStack(alignment: .leading, spacing: 0) {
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
                    .padding(.horizontal, Metrics.listInset)
                }
                .frame(height: allocatedHeight)
                .scrollDisabled(!needsScroll)
                .scrollIndicators(needsScroll ? .automatic : .hidden)
                .scrollBounceBehavior(.basedOnSize)
            }
        }
        .padding(.vertical, Metrics.listInset)
        .accessibilityElement(children: .contain)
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
        .padding(.horizontal, Metrics.margin)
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

    @State private var refreshAngle: Double = 0

    private var footer: some View {
        HStack(spacing: 2) {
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
            // SF Symbols carry ~1pt of horizontal sidebearing; pull the
            // leading gear out by that much so its ink lines up with the
            // section headers, row logos, and inset divider on `Metrics.margin`.
            .padding(.leading, -1)
            .help("Settings")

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

/// Tracks the visible height of the screen currently hosting the panel,
/// updating if the menu bar popover opens on another display or the Dock /
/// screen geometry changes.
private struct WindowScreenObserver: NSViewRepresentable {
    static var fallbackVisibleHeight: CGFloat {
        (NSScreen.main ?? NSScreen.screens.first)?.visibleFrame.height ?? 800
    }

    var onVisibleHeightChange: (CGFloat) -> Void

    func makeNSView(context: Context) -> ObserverView {
        let view = ObserverView()
        view.onVisibleHeightChange = onVisibleHeightChange
        return view
    }

    func updateNSView(_ nsView: ObserverView, context: Context) {
        nsView.onVisibleHeightChange = onVisibleHeightChange
        nsView.reportCurrentHeight()
    }

    final class ObserverView: NSView {
        var onVisibleHeightChange: ((CGFloat) -> Void)?
        private var observers: [NSObjectProtocol] = []
        private var lastReportedHeight: CGFloat?

        deinit {
            removeObservers()
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            removeObservers()

            let center = NotificationCenter.default
            if let window {
                observers.append(
                    center.addObserver(
                        forName: NSWindow.didChangeScreenNotification,
                        object: window,
                        queue: .main
                    ) { [weak self] _ in
                        self?.reportCurrentHeight()
                    }
                )
                observers.append(
                    center.addObserver(
                        forName: NSWindow.didBecomeKeyNotification,
                        object: window,
                        queue: .main
                    ) { [weak self] _ in
                        self?.reportCurrentHeight()
                    }
                )
            }

            observers.append(
                center.addObserver(
                    forName: NSApplication.didChangeScreenParametersNotification,
                    object: nil,
                    queue: .main
                ) { [weak self] _ in
                    self?.reportCurrentHeight()
                }
            )

            reportCurrentHeight()
        }

        func reportCurrentHeight() {
            let screen = window?.screen ?? NSScreen.main ?? NSScreen.screens.first
            guard let height = screen?.visibleFrame.height else { return }
            if let last = lastReportedHeight, abs(last - height) < 0.5 { return }
            lastReportedHeight = height
            DispatchQueue.main.async { [weak self] in
                self?.onVisibleHeightChange?(height)
            }
        }

        private func removeObservers() {
            let center = NotificationCenter.default
            for observer in observers {
                center.removeObserver(observer)
            }
            observers.removeAll()
        }
    }
}
