#!/usr/bin/env swift
// Usage: swift scripts/render-icon.swift
// Draws the app icon and writes every size used by the app, the DMG and the website.
import SwiftUI

/// A black island hanging from the top edge, ringed by a beach and ever deeper water. Units are 1/1024 of the canvas.
struct IconArtwork {
    let pixels: Int
    var margin: CGFloat = 100

    private var isSmall: Bool { pixels <= 32 }

    private var plate: CGRect {
        CGRect(x: 0, y: 0, width: 1024, height: 1024).insetBy(dx: margin, dy: margin)
    }

    private struct Water {
        let distance: CGFloat
        let wobble: CGFloat
        let top: UInt32
        let bottom: UInt32
    }

    private var layers: [Water] {
        let beach = Water(distance: isSmall ? 74 : 54, wobble: 0.03, top: 0xFFF1CE, bottom: 0xF1CC8B)
        let lagoon = Water(distance: isSmall ? 215 : 168, wobble: 0.05, top: 0x5CE6D5, bottom: 0x27BFB6)
        let reef = Water(distance: isSmall ? 370 : 300, wobble: 0.06, top: 0x1AA9A7, bottom: 0x0E8792)
        let shelf = Water(distance: 446, wobble: 0.06, top: 0x0F7C89, bottom: 0x085A6E)
        return isSmall ? [reef, lagoon, beach] : [shelf, reef, lagoon, beach]
    }

    private var islandSize: CGSize {
        isSmall ? CGSize(width: 440, height: 220) : CGSize(width: 424, height: 172)
    }

    func image() -> CGImage? {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(
                  data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              )
        else { return nil }
        let scale = CGFloat(pixels) / 1024
        context.translateBy(x: 0, y: CGFloat(pixels))
        context.scaleBy(x: scale, y: -scale)
        context.interpolationQuality = .high

        let outline = RoundedRectangle(cornerRadius: plate.width * 0.225, style: .continuous).path(in: plate).cgPath
        if margin > 0 {
            fill(outline, 0x04303C, in: context, shadow: Shadow(drop: 12, blur: 26, color: color(0x000000, 0.36)))
        }
        context.addPath(outline)
        context.clip()
        paint(top: 0x0A5668, bottom: 0x03212D, in: context)

        for (index, layer) in layers.enumerated() {
            let path = coastline(layer, seed: 0.9 + CGFloat(index) * 0.55)
            let shadow = Shadow(drop: 12, blur: 44, color: color(0x011A23, isSmall ? 0.25 : 0.5))
            fill(path, layer.top, in: context, shadow: shadow)
            context.saveGState()
            context.addPath(path)
            context.clip()
            paint(top: layer.top, bottom: layer.bottom, in: context, until: plate.minY + 86 + layer.distance)
            context.restoreGState()
        }
        drawIsland(in: context)
        if !isSmall { drawRim(outline, in: context) }
        return context.makeImage()
    }

    private func drawIsland(in context: CGContext) {
        let size = islandSize
        let rect = CGRect(x: 512 - size.width / 2, y: plate.minY, width: size.width, height: size.height)
        let radius: CGFloat = isSmall ? 90 : 84
        let shape = UnevenRoundedRectangle(
            bottomLeadingRadius: radius, bottomTrailingRadius: radius, style: .continuous
        ).path(in: rect).cgPath
        fill(shape, 0x050708, in: context, shadow: Shadow(drop: 16, blur: 30, color: color(0x5A3408, 0.55)))
        guard pixels > 16 else { return }
        let diameter: CGFloat = isSmall ? 96 : 68
        let sun = CGRect(
            x: rect.maxX - 64 - diameter, y: rect.midY - diameter / 2, width: diameter, height: diameter
        )
        let glow = Shadow(drop: 0, blur: 46, color: color(0xFF8A47, 0.75))
        fill(CGPath(ellipseIn: sun, transform: nil), 0xFFA066, in: context, shadow: isSmall ? nil : glow)
    }

    private func drawRim(_ outline: CGPath, in context: CGContext) {
        context.saveGState()
        context.addPath(outline)
        context.setLineWidth(6)
        context.replacePathWithStrokedPath()
        context.clip()
        let colors = [color(0xFFFFFF, 0.38), color(0xFFFFFF, 0.02), color(0xFFFFFF, 0.1)] as CFArray
        if let gradient = CGGradient(colorsSpace: nil, colors: colors, locations: [0, 0.4, 1]) {
            context.drawLinearGradient(
                gradient, start: CGPoint(x: 512, y: plate.minY), end: CGPoint(x: 512, y: plate.maxY), options: []
            )
        }
        context.restoreGState()
    }

    /// The island's outline pushed outwards, with irregularities that grow with distance.
    private func coastline(_ layer: Water, seed: CGFloat) -> CGPath {
        let half = CGSize(width: islandSize.width / 2 + layer.distance, height: islandSize.height + layer.distance)
        let radius = min(half.width, half.height) * 0.92
        let points = (0 ..< 360).map { step -> CGPoint in
            let angle = CGFloat(step) / 180 * .pi
            let wave = 0.5 * sin(2 * angle + seed) + 0.45 * sin(3 * angle + seed * 2.3) + 0.22 * sin(5 * angle - seed)
            let reach = 1 + layer.wobble * wave
            let x = radius * cos(angle) + (half.width - radius) * tanh(2.6 * cos(angle))
            let y = radius * sin(angle) + (half.height - radius) * tanh(2.6 * sin(angle))
            return CGPoint(x: 512 + x * reach, y: plate.minY + y * reach)
        }
        let path = CGMutablePath()
        path.addLines(between: points)
        path.closeSubpath()
        return path
    }

    private struct Shadow {
        let drop: CGFloat
        let blur: CGFloat
        let color: CGColor
    }

    private func fill(_ path: CGPath, _ hex: UInt32, in context: CGContext, shadow: Shadow? = nil) {
        context.saveGState()
        if let shadow {
            // Shadows ignore the transform, so they are scaled by hand and point down in device space.
            let scale = CGFloat(pixels) / 1024
            let offset = CGSize(width: 0, height: -shadow.drop * scale)
            context.setShadow(offset: offset, blur: shadow.blur * scale, color: shadow.color)
        }
        context.addPath(path)
        context.setFillColor(color(hex))
        context.fillPath()
        context.restoreGState()
    }

    private func paint(top: UInt32, bottom: UInt32, in context: CGContext, until end: CGFloat = 924) {
        guard let gradient = CGGradient(
            colorsSpace: nil, colors: [color(top), color(bottom)] as CFArray, locations: [0, 1]
        ) else { return }
        context.drawLinearGradient(
            gradient, start: CGPoint(x: 512, y: plate.minY), end: CGPoint(x: 512, y: end),
            options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
        )
    }

    private func color(_ hex: UInt32, _ alpha: CGFloat = 1) -> CGColor {
        CGColor(
            srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255,
            blue: CGFloat(hex & 0xFF) / 255, alpha: alpha
        )
    }
}

let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()

func write(_ artwork: IconArtwork, to path: String) throws {
    guard let image = artwork.image(),
          let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
    else { throw CocoaError(.fileWriteUnknown) }
    try data.write(to: root.appending(path: path))
}

for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let pixels = points * scale
        // One pixel of margin keeps the 16 px plate on the pixel grid.
        let artwork = IconArtwork(pixels: pixels, margin: pixels == 16 ? 64 : 100)
        let suffix = scale == 2 ? "@2x" : ""
        try write(artwork, to: "App/Assets.xcassets/AppIcon.appiconset/icon_\(points)x\(points)\(suffix).png")
    }
}

try write(IconArtwork(pixels: 1024), to: "Brand/icon.png")
try write(IconArtwork(pixels: 256), to: "docs/assets/icon.png")
try write(IconArtwork(pixels: 32, margin: 0), to: "docs/assets/favicon.png")
try write(IconArtwork(pixels: 180, margin: 0), to: "docs/assets/touch-icon.png")
