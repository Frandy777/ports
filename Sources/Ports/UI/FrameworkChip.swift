import SwiftUI

/// The logo at the head of every row. Bundled vector logos when we have one,
/// a tinted monogram or SF Symbol otherwise — rendered directly without a
/// backdrop plate or border so the row stays light and uncluttered.
///
/// Decorative: the row already names the framework in its subtitle, so the chip
/// is hidden from VoiceOver rather than read out twice.
struct FrameworkChip: View {
    let framework: Framework
    var size: CGFloat = 20

    var body: some View {
        mark
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }

    @ViewBuilder
    private var mark: some View {
        if let asset = framework.assetName {
            Image(asset)
                .renderingMode(framework.usesTemplateRendering ? .template : .original)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .foregroundStyle(.primary)
        } else if let symbol = framework.symbolName {
            Image(systemName: symbol)
                .font(.system(size: size * 0.72, weight: .medium))
                .foregroundStyle(.secondary)
        } else {
            Text(framework.monogram)
                .font(.system(size: size * 0.55, weight: .bold, design: .rounded))
                .foregroundStyle(framework.tint)
                .minimumScaleFactor(0.6)
                .lineLimit(1)
        }
    }
}
