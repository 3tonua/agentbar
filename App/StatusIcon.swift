import AppKit

enum StatusIcon {
    static func image(attention: Int, running: Int, expanded: Bool, demo: Bool) -> NSImage {
        let title: String
        if expanded {
            title = "\(running) ▶  \(attention) !"
        } else if attention > 0 {
            title = "\(attention)"
        } else {
            title = ""
        }
        let glyph = glyphImage()
        let font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        let titleSize = (title as NSString).size(withAttributes: [.font: font])
        let demoWidth: CGFloat = demo ? 34 : 0
        let width = 18 + (title.isEmpty ? 0 : titleSize.width + 4) + demoWidth
        let size = NSSize(width: max(18, width), height: 18)
        let image = NSImage(size: size, flipped: false) { rect in
            glyph.draw(in: NSRect(x: 1, y: 1, width: 16, height: 16))
            var x: CGFloat = 18
            if !title.isEmpty {
                (title as NSString).draw(
                    at: NSPoint(x: x, y: 2),
                    withAttributes: [
                        .font: font,
                        .foregroundColor: NSColor.labelColor,
                    ]
                )
                x += titleSize.width + 4
            }
            if demo {
                ("Demo" as NSString).draw(
                    at: NSPoint(x: x, y: 3),
                    withAttributes: [
                        .font: NSFont.systemFont(ofSize: 9, weight: .semibold),
                        .foregroundColor: NSColor.secondaryLabelColor,
                    ]
                )
            }
            return true
        }
        image.isTemplate = !demo
        return image
    }

    static func glyphImage() -> NSImage {
        let image = NSImage(size: NSSize(width: 16, height: 16), flipped: false) { _ in
            NSColor.black.setFill()
            roundedBar(x: 2.0, height: 8, y: 4)
            roundedBar(x: 6.5, height: 13, y: 1.5)
            roundedBar(x: 11.0, height: 8, y: 4)
            return true
        }
        image.isTemplate = true
        return image
    }

    private static func roundedBar(x: CGFloat, height: CGFloat, y: CGFloat) {
        let rect = NSRect(x: x, y: y, width: 3, height: height)
        NSBezierPath(roundedRect: rect, xRadius: 1.2, yRadius: 1.2).fill()
    }
}
