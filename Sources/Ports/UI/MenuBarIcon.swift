import AppKit

/// The status item glyph: a socket, outlined when the machine is quiet and
/// filled once something is listening. Drawn rather than shipped as an asset so
/// it stays crisp at every menu bar height and follows the template tint.
enum MenuBarIcon {
    static let idle = make(filled: false)
    static let active = make(filled: true)

    static func image(active isActive: Bool) -> NSImage {
        isActive ? active : idle
    }

    private static func make(filled: Bool) -> NSImage {
        let size = NSSize(width: 17, height: 17)
        let image = NSImage(size: size, flipped: false) { _ in
            let body = NSBezierPath(
                roundedRect: NSRect(x: 1.75, y: 2.75, width: 13.5, height: 11.5),
                xRadius: 3.25,
                yRadius: 3.25
            )
            let slots = NSBezierPath()
            for x in [5.6, 9.4] as [CGFloat] {
                slots.append(
                    NSBezierPath(roundedRect: NSRect(x: x, y: 5.9, width: 2.0, height: 5.2), xRadius: 1, yRadius: 1)
                )
            }

            NSColor.black.setFill()
            NSColor.black.setStroke()

            if filled {
                let cutout = body.copy() as! NSBezierPath
                cutout.append(slots.reversed)
                cutout.windingRule = .evenOdd
                cutout.fill()
            } else {
                body.lineWidth = 1.4
                body.stroke()
                slots.fill()
            }
            return true
        }
        image.isTemplate = true
        return image
    }
}
