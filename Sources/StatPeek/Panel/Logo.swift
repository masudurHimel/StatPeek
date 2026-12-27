import AppKit
import SwiftUI

/// The heartbeat line that ends in a dot, on a 100-point grid with y pointing
/// down. Scripts/make-icon.swift draws the same shape for the app icon.
enum Logo {
    static let line = [CGPoint(x: 15, y: 56), CGPoint(x: 31, y: 56), CGPoint(x: 43, y: 27),
                       CGPoint(x: 57, y: 74), CGPoint(x: 65, y: 56)]
    static let dot = CGRect(x: 71.5, y: 47.5, width: 17, height: 17)
    static let lineWidth: CGFloat = 9

    /// A template image: macOS draws it black or white to suit the menu bar.
    static func menuBarImage() -> NSImage {
        let side: CGFloat = 18
        let image = NSImage(size: NSSize(width: side, height: side), flipped: true) { _ in
            // Crop the grid's empty edge so the shape fills the menu bar slot.
            let scale = side / 84
            let transform = NSAffineTransform()
            transform.scale(by: scale)
            transform.translateX(by: -8, yBy: -8)
            transform.concat()

            NSColor.black.set()
            let path = NSBezierPath()
            path.move(to: line[0])
            line.dropFirst().forEach { path.line(to: $0) }
            path.lineWidth = lineWidth
            path.lineCapStyle = .round
            path.lineJoinStyle = .round
            path.stroke()
            NSBezierPath(ovalIn: dot).fill()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "StatPeek"
        return image
    }
}

/// The app icon, drawn small in the panel header.
struct LogoBadge: View {
    var side: CGFloat = 38

    var body: some View {
        Canvas { context, size in
            context.scaleBy(x: size.width / 100, y: size.height / 100)
            context.translateBy(x: 9, y: 9)
            context.scaleBy(x: 0.82, y: 0.82)
            var path = Path()
            path.addLines(Logo.line)
            context.stroke(path, with: .color(.white),
                           style: StrokeStyle(lineWidth: Logo.lineWidth, lineCap: .round, lineJoin: .round))
            context.fill(Path(ellipseIn: Logo.dot), with: .color(Color(red: 1, green: 0.88, blue: 0.54)))
        }
        .frame(width: side, height: side)
        .background(LinearGradient(colors: [Color(red: 1, green: 0.49, blue: 0.42), Color(red: 0.85, green: 0.15, blue: 0.27)],
                                   startPoint: .top, endPoint: .bottom))
        .clipShape(RoundedRectangle(cornerRadius: side * 0.24, style: .continuous))
        .accessibilityHidden(true)
    }
}
