import SwiftUI

/// The header and footer controls.
///
/// `.accessoryBar` was the obvious stock choice, but on macOS 26 it floats a
/// full rounded plate under the pointer — far too much chrome for a 322pt
/// panel, and not what the system's own menu bar items do. They leave the
/// control where it is and simply bring the glyph up from secondary to full
/// strength. That is all this does.
///
/// The glyph keeps its natural size; the click target is padded out around it
/// to the 20×20pt minimum the HIG asks for. `Metrics.barPadding` subtracts that
/// padding again on the outside, so what lands on the margin is the mark rather
/// than its hit area.
struct PanelControlStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        Content(configuration: configuration)
    }

    private struct Content: View {
        let configuration: Configuration

        @State private var isHovering = false
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            configuration.label
                .foregroundStyle(tint)
                // A uniform inset around glyph and text alike, so one outer
                // padding lands every control in the bar on the same margin.
                .padding(.horizontal, Metrics.controlInset)
                .frame(minWidth: Metrics.minimumTarget, minHeight: Metrics.minimumTarget)
                .contentShape(.rect)
                .onHover { isHovering = $0 }
                .animation(.easeOut(duration: 0.12), value: isHovering)
        }

        private var tint: HierarchicalShapeStyle {
            guard isEnabled else { return .tertiary }
            if configuration.isPressed { return .secondary }
            return isHovering ? .primary : .secondary
        }
    }
}

extension ButtonStyle where Self == PanelControlStyle {
    static var panelControl: PanelControlStyle { PanelControlStyle() }
}
