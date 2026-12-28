import SwiftUI

/// Shared geometry.
///
/// One leading margin, so the section headers, the row logos and the footer
/// controls all sit on the same vertical line; one corner radius family for the
/// surfaces the app draws itself. System controls keep their own shape — on
/// macOS 26 that is Liquid Glass, and it is not ours to override.
enum Metrics {
    /// Panel edge to the first glyph of any section.
    static let margin: CGFloat = 12

    /// How far the list is inset from the panel edge. A row highlight bleeds
    /// this far past the text on both sides, the way selection does in a
    /// system sidebar.
    static let listInset: CGFloat = 6

    /// Padding inside a row, chosen so its logo lands on `margin`.
    static var rowPadding: CGFloat { margin - listInset }

    /// Rounding for the row highlight and other app-drawn plates.
    static let corner: CGFloat = 7

    /// macOS rounds app icons on a superellipse at roughly 22.4% of the tile,
    /// so a logo chip reads as an icon rather than a rounded box.
    static func iconCorner(for size: CGFloat) -> CGFloat { size * 0.2237 }

    /// Smallest comfortable click target on macOS, per the HIG's control-size
    /// table. Glyphs may be smaller; the target may not.
    static let minimumTarget: CGFloat = 20

    /// How far a `PanelControlStyle` control insets its own glyph, to reach the
    /// `minimumTarget` click area without growing the mark.
    static let controlInset: CGFloat = 5

    /// Outer padding for a bar of `PanelControlStyle` controls. The inset above
    /// is subtracted here, so the two cancel and the glyph itself — the only
    /// thing visible at rest — lands on `margin`, in line with the title and
    /// the row logos.
    static var barPadding: CGFloat { margin - controlInset }
}
