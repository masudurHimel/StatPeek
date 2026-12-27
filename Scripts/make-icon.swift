// Draws StatPeek's app icon (1024×1024 PNG) with CoreGraphics: a red tile with
// the heartbeat line that ends in a dot. Same shape as Sources/StatPeek/Panel/Logo.swift.
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers

func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat) -> CGColor {
    CGColor(red: r / 255, green: g / 255, blue: b / 255, alpha: 1)
}

let side: CGFloat = 1024
let space = CGColorSpaceCreateDeviceRGB()
guard let context = CGContext(
    data: nil, width: Int(side), height: Int(side), bitsPerComponent: 8, bytesPerRow: 0, space: space,
    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
) else { fatalError("no context") }

// Red tile, with the same margin and corners as the other Peek icons.
let margin: CGFloat = 92
let tile = CGRect(x: margin, y: margin, width: side - 2 * margin, height: side - 2 * margin)
context.saveGState()
context.addPath(CGPath(roundedRect: tile, cornerWidth: 190, cornerHeight: 190, transform: nil))
context.clip()
let gradient = CGGradient(colorsSpace: space, colors: [rgb(255, 125, 107), rgb(217, 37, 70)] as CFArray, locations: [0, 1])!
context.drawLinearGradient(gradient, start: CGPoint(x: 0, y: tile.maxY), end: CGPoint(x: 0, y: tile.minY), options: [])
context.restoreGState()

// The logo grid is 100 points with y pointing down, inset to 82% of the tile.
context.translateBy(x: tile.minX, y: tile.maxY)
context.scaleBy(x: tile.width / 100, y: -tile.height / 100)
context.translateBy(x: 9, y: 9)
context.scaleBy(x: 0.82, y: 0.82)

context.setStrokeColor(rgb(255, 255, 255))
context.setLineWidth(9)
context.setLineCap(.round)
context.setLineJoin(.round)
context.addLines(between: [CGPoint(x: 15, y: 56), CGPoint(x: 31, y: 56), CGPoint(x: 43, y: 27),
                           CGPoint(x: 57, y: 74), CGPoint(x: 65, y: 56)])
context.strokePath()
context.setFillColor(rgb(255, 224, 138))
context.fillEllipse(in: CGRect(x: 71.5, y: 47.5, width: 17, height: 17))

let folder = URL(fileURLWithPath: ".build/icon", isDirectory: true)
try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
let file = folder.appendingPathComponent("StatPeek-1024.png")
guard let image = context.makeImage(),
      let destination = CGImageDestinationCreateWithURL(file as CFURL, UTType.png.identifier as CFString, 1, nil)
else { fatalError("no image") }
CGImageDestinationAddImage(destination, image, nil)
guard CGImageDestinationFinalize(destination) else { fatalError("write failed") }
print("wrote \(file.path)")
