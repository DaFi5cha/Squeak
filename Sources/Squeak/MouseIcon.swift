import AppKit

extension NSImage {
    static func mouseBattery(percent: Int, charging: Bool) -> NSImage {
        let level = CGFloat(min(100, max(0, percent))) / 100
        let image = NSImage(size: NSSize(width: charging ? 24 : 14, height: 18), flipped: false) { _ in
            NSColor.black.set()
            let outline = NSRect(x: 1.25, y: 1.25, width: 11.5, height: 15.5)
            let mouse = NSBezierPath(roundedRect: outline, xRadius: 5.5, yRadius: 5.5)
            mouse.lineWidth = 1.5
            mouse.stroke()

            let wheel = NSRect(x: 6, y: 10, width: 2, height: 4.5)
            NSRect(x: 6.5, y: 14, width: 1, height: 3).fill()
            NSBezierPath(roundedRect: wheel, xRadius: 1, yRadius: 1).fill()

            let inside = outline.insetBy(dx: 1.75, dy: 1.75)
            let fill = NSBezierPath(rect: inside)
            // Keep a transparent gap around the wheel even when the mouse is fully charged.
            let gap = NSRect(x: wheel.minX - 1, y: wheel.minY - 1, width: 4, height: 9)
            fill.appendRoundedRect(gap, xRadius: 2, yRadius: 2)
            fill.windingRule = .evenOdd
            NSGraphicsContext.saveGraphicsState()
            NSBezierPath(roundedRect: inside, xRadius: 3.75, yRadius: 3.75).addClip()
            fill.addClip()
            NSRect(x: inside.minX, y: inside.minY, width: inside.width, height: inside.height * level).fill()
            NSGraphicsContext.restoreGraphicsState()

            if charging {
                NSImage(systemSymbolName: "bolt.fill", accessibilityDescription: nil)?
                    .draw(in: NSRect(x: 15, y: 2, width: 9, height: 14))
            }
            return true
        }
        image.isTemplate = true
        return image
    }
}
