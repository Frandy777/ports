import SwiftUI

/// The square logo at the head of every row. Bundled vector logos when we have
/// one, a tinted monogram otherwise — same silhouette either way, so the column
/// stays even.
///
/// Decorative: the row already names the framework in its subtitle, so the chip
/// is hidden from VoiceOver rather than read out twice.
struct FrameworkChip: View {
    let framework: Framework
    var size: CGFloat = 26

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Metrics.iconCorner(for: size), style: .continuous)
    }

    var body: some View {
        shape
            .fill(backdrop)
            .overlay { mark }
            // A hairline keeps the fixed white and black plates from bleeding
            // into the panel behind them, the same way the system outlines app
            // icons in a list.
            .overlay { shape.strokeBorder(.separator, lineWidth: 0.5) }
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private var mark: some View {
        if let asset = framework.assetName {
            Image(asset)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .padding(size * 0.17)
        } else if let symbol = framework.symbolName {
            Image(systemName: symbol)
                .font(.system(size: size * 0.44, weight: .medium))
                .foregroundStyle(framework.ink)
        } else {
            Text(framework.monogram)
                .font(.system(size: size * 0.38, weight: .semibold, design: .rounded))
                .foregroundStyle(framework.ink)
                .minimumScaleFactor(0.6)
                .padding(.horizontal, 2)
        }
    }

    /// Bundled logos are full-colour artwork and get a neutral plate to sit on.
    /// Everything else is drawn as an app icon would be — brand colour edge to
    /// edge — which is both the more familiar shape and the only way the mark
    /// keeps its contrast in light and dark alike.
    private var backdrop: Color {
        if let plate = framework.logoBackdrop { return plate }
        if framework.assetName != nil { return Color.primary.opacity(0.05) }
        return framework.tint
    }
}
