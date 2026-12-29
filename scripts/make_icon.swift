// Draws the SwipeSmith app icon (1024x1024 PNG) with CoreGraphics.
// Usage: swift scripts/make_icon.swift Resources/AppIcon-1024.png
import AppKit
import CoreGraphics
import Foundation

let outputPath = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "Resources/AppIcon-1024.png"
let size = 1024
let space = CGColorSpace(name: CGColorSpace.sRGB)!
let ctx = CGContext(
    data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: 0,
    space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
)!
ctx.setAllowsAntialiasing(true)
ctx.setShouldAntialias(true)
ctx.interpolationQuality = .high

func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
    CGColor(
        srgbRed: CGFloat((hex >> 16) & 0xFF) / 255,
        green: CGFloat((hex >> 8) & 0xFF) / 255,
        blue: CGFloat(hex & 0xFF) / 255,
        alpha: alpha
    )
}

// Apple-style icon grid: 824pt body centred in a 1024 canvas with ~185pt corners.
let inset: CGFloat = 100
let body = CGRect(x: inset, y: inset, width: CGFloat(size) - inset * 2, height: CGFloat(size) - inset * 2)
let radius: CGFloat = 186
let shape = CGPath(roundedRect: body, cornerWidth: radius, cornerHeight: radius, transform: nil)

// Soft drop shadow under the plate.
ctx.saveGState()
ctx.setShadow(offset: CGSize(width: 0, height: -18), blur: 36, color: color(0x000000, 0.38))
ctx.addPath(shape)
ctx.setFillColor(color(0x0B1230))
ctx.fillPath()
ctx.restoreGState()

// Background gradient.
ctx.saveGState()
ctx.addPath(shape)
ctx.clip()

let bg = CGGradient(
    colorsSpace: space,
    colors: [color(0x3B3FD6), color(0x1B1F6B), color(0x0A0E2C)] as CFArray,
    locations: [0.0, 0.52, 1.0]
)!
ctx.drawLinearGradient(
    bg, start: CGPoint(x: 240, y: 980), end: CGPoint(x: 800, y: 80),
    options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
)

// Cool glow behind the glyph.
let glow = CGGradient(
    colorsSpace: space,
    colors: [color(0x4CC9FF, 0.55), color(0x4CC9FF, 0.0)] as CFArray,
    locations: [0.0, 1.0]
)!
ctx.drawRadialGradient(
    glow, startCenter: CGPoint(x: 512, y: 560), startRadius: 0,
    endCenter: CGPoint(x: 512, y: 560), endRadius: 470,
    options: []
)

// Faint soft sheen in the upper-left, no hard edges.
let sheen = CGGradient(
    colorsSpace: space,
    colors: [color(0xFFFFFF, 0.20), color(0xFFFFFF, 0.06), color(0xFFFFFF, 0.0)] as CFArray,
    locations: [0.0, 0.45, 1.0]
)!
ctx.drawRadialGradient(
    sheen, startCenter: CGPoint(x: 330, y: 850), startRadius: 0,
    endCenter: CGPoint(x: 330, y: 850), endRadius: 560,
    options: []
)
ctx.restoreGState()

// Inner hairline highlight.
ctx.saveGState()
ctx.addPath(shape)
ctx.setLineWidth(5)
ctx.setStrokeColor(color(0xFFFFFF, 0.26))
ctx.strokePath()
ctx.restoreGState()

// MARK: - Glyph: three finger trails swiping down into an arrow, plus a smith's spark.

struct Trail { let x: CGFloat; let top: CGFloat; let bottom: CGFloat }
let trails = [
    Trail(x: 362, top: 716, bottom: 560),
    Trail(x: 512, top: 752, bottom: 520),
    Trail(x: 662, top: 716, bottom: 560),
]
let trailWidth: CGFloat = 86

for trail in trails {
    let rect = CGRect(
        x: trail.x - trailWidth / 2, y: trail.bottom - trailWidth / 2,
        width: trailWidth, height: trail.top - trail.bottom + trailWidth
    )
    let path = CGPath(roundedRect: rect, cornerWidth: trailWidth / 2, cornerHeight: trailWidth / 2, transform: nil)
    ctx.saveGState()
    ctx.addPath(path)
    ctx.clip()
    let grad = CGGradient(
        colorsSpace: space,
        colors: [color(0xFFFFFF, 1.0), color(0xC9F1FF, 0.95), color(0x8FD8FF, 0.22)] as CFArray,
        locations: [0.0, 0.34, 1.0]
    )!
    ctx.drawLinearGradient(
        grad, start: CGPoint(x: trail.x, y: trail.bottom - trailWidth / 2),
        end: CGPoint(x: trail.x, y: trail.top + trailWidth / 2), options: []
    )
    ctx.restoreGState()
    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: 30, color: color(0x7DE3FF, 0.55))
    ctx.addPath(path)
    ctx.setFillColor(color(0xFFFFFF, 0.08))
    ctx.fillPath()
    ctx.restoreGState()
}

// Downward chevron: the swipe direction, drawn as one bold rounded stroke.
ctx.saveGState()
let chevron = CGMutablePath()
chevron.move(to: CGPoint(x: 322, y: 458))
chevron.addLine(to: CGPoint(x: 512, y: 286))
chevron.addLine(to: CGPoint(x: 702, y: 458))
ctx.addPath(chevron)
ctx.setLineWidth(92)
ctx.setLineCap(.round)
ctx.setLineJoin(.round)
ctx.setStrokeColor(color(0xF7FCFF, 0.98))
ctx.setShadow(offset: CGSize(width: 0, height: -4), blur: 34, color: color(0x50C8FF, 0.55))
ctx.strokePath()
ctx.restoreGState()

// Small amber sparkle: the "smith" accent.
func sparkle(center: CGPoint, radius: CGFloat, color c: CGColor) {
    let path = CGMutablePath()
    let inner = radius * 0.3
    for i in 0..<8 {
        let angle = CGFloat(i) * .pi / 4 + .pi / 2
        let r = i % 2 == 0 ? radius : inner
        let p = CGPoint(x: center.x + cos(angle) * r, y: center.y + sin(angle) * r)
        if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
    }
    path.closeSubpath()
    ctx.saveGState()
    ctx.setShadow(offset: .zero, blur: 24, color: color(0xFFC857, 0.8))
    ctx.addPath(path)
    ctx.setFillColor(c)
    ctx.fillPath()
    ctx.restoreGState()
}
sparkle(center: CGPoint(x: 756, y: 756), radius: 46, color: color(0xFFC857))
sparkle(center: CGPoint(x: 806, y: 690), radius: 19, color: color(0xFFE0A0))

// MARK: - Write PNG.
let image = ctx.makeImage()!
let dest = URL(fileURLWithPath: outputPath)
let rep = NSBitmapImageRep(cgImage: image)
let data = rep.representation(using: .png, properties: [:])!
try data.write(to: dest)
print("wrote \(outputPath)")
