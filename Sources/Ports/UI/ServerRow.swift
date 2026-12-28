import AppKit
import SwiftUI

/// One running server. Click to open it, hover to reveal the stop button.
struct ServerRow: View {
    /// Fixed so the panel can size its list without measuring.
    static let height: CGFloat = 42

    let server: ServerProcess
    let isStopping: Bool
    let onStop: () -> Void

    @State private var isHovering = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        // The open action and the stop action are siblings rather than nested
        // buttons, so each gets its own hit region and its own VoiceOver element.
        HStack(spacing: 8) {
            Button(action: open) {
                HStack(spacing: 10) {
                    FrameworkChip(framework: server.framework)

                    VStack(alignment: .leading, spacing: 1) {
                        Text(server.label)
                            .font(.body.weight(.medium))
                            .foregroundStyle(.primary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                        Text(server.detail)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 4)

                    portBadge
                }
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .disabled(server.url == nil)
            .accessibilityLabel(accessibilityLabel)
            .accessibilityHint(server.url.map { "Opens \($0.absoluteString)" } ?? "")

            StopButton(isStopping: isStopping, serverName: server.label, action: onStop)
                // Kept in the layout at all times: hidden from the eye until the
                // pointer arrives, but always reachable by VoiceOver.
                .opacity(isHovering || isStopping ? 1 : 0)
        }
        .padding(.leading, Metrics.rowPadding)
        // The stop glyph is smaller than its click target, so the trailing
        // padding is pulled in by the difference — that lands the ✕ itself on
        // the same margin as the refresh button above and Quit below.
        .padding(.trailing, Metrics.rowPadding - StopButton.opticalInset)
        .frame(height: Self.height)
        .background {
            RoundedRectangle(cornerRadius: Metrics.corner, style: .continuous)
                .fill(isHovering ? AnyShapeStyle(.quinary) : AnyShapeStyle(.clear))
        }
        .animation(reduceMotion ? nil : .smooth(duration: 0.18), value: isHovering)
        .onHover { isHovering = $0 }
        .help(server.commandLine)
        .contextMenu {
            if let url = server.url {
                Button("Open in Browser") { NSWorkspace.shared.open(url) }
                Button("Copy URL") { copy(url.absoluteString) }
            }
            if let directory = server.workingDirectory {
                Button("Reveal Project in Finder") {
                    NSWorkspace.shared.selectFile(nil, inFileViewerRootedAtPath: directory)
                }
            }
            Button("Copy PID") { copy(String(server.pid)) }
            Divider()
            Button("Stop Server", role: .destructive, action: onStop)
        }
    }

    /// Spelled out, because the visible row leans on layout and a logo to say
    /// the same thing.
    private var accessibilityLabel: String {
        "\(server.label), \(server.framework.displayName), port \(server.port), up \(ServerProcess.formatUptime(server.uptime))"
    }

    private var portBadge: some View {
        Text(verbatim: String(server.port))
            .font(.callout)
            .monospacedDigit()
            .foregroundStyle(.secondary)
            .padding(.horizontal, 7)
            .padding(.vertical, 2)
            .background(.quaternary, in: .capsule)
    }

    private func open() {
        guard let url = server.url else { return }
        NSWorkspace.shared.open(url)
    }

    private func copy(_ value: String) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(value, forType: .string)
    }
}

/// The system's inline remove control — the same mark Safari and token fields
/// use. Stays out of the way until you hover the row, then turns red under the
/// pointer.
///
/// The glyph is small; the click target is not. macOS asks for at least
/// 20×20pt, so the button is padded out to that even though the ✕ is smaller.
private struct StopButton: View {
    static let glyph: CGFloat = 15
    /// How far the glyph sits inside its padded-out click target.
    static var opticalInset: CGFloat { (Metrics.minimumTarget - glyph) / 2 }

    let isStopping: Bool
    let serverName: String
    let action: () -> Void

    @State private var isHovering = false

    var body: some View {
        Button(action: action) {
            ZStack {
                if isStopping {
                    ProgressView()
                        .controlSize(.small)
                        .scaleEffect(0.6)
                } else {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: Self.glyph))
                        .symbolRenderingMode(.hierarchical)
                        .foregroundStyle(isHovering ? AnyShapeStyle(Color.red) : AnyShapeStyle(.secondary))
                }
            }
            .frame(width: Metrics.minimumTarget, height: Metrics.minimumTarget)
            .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .disabled(isStopping)
        .onHover { isHovering = $0 }
        .help("Stop this server")
        .accessibilityLabel(isStopping ? "Stopping \(serverName)" : "Stop \(serverName)")
    }
}
