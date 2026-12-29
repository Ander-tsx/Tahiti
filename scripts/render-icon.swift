#!/usr/bin/env swift
// Usage: swift scripts/render-icon.swift
// Cuts Brand/artwork.png into the app icon and writes every size used by the app, the DMG and the website.
import SwiftUI

/// Units are 1/1024 of the canvas.
struct IconArtwork {
    let source: CGImage
    let pixels: Int
    var margin: CGFloat = 100

    func image() -> CGImage? {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(
                  data: nil, width: pixels, height: pixels, bitsPerComponent: 8, bytesPerRow: 0, space: space,
                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
              )
        else { return nil }
        let scale = CGFloat(pixels) / 1024
        context.scaleBy(x: scale, y: scale)
        context.interpolationQuality = .high
        let plate = CGRect(x: 0, y: 0, width: 1024, height: 1024).insetBy(dx: margin, dy: margin)
        let outline = RoundedRectangle(cornerRadius: plate.width * 0.225, style: .continuous).path(in: plate).cgPath
        if margin > 0 {
            context.saveGState()
            // Shadows ignore the transform, so they are scaled by hand.
            context.setShadow(
                offset: CGSize(width: 0, height: -12 * scale), blur: 26 * scale, color: CGColor(gray: 0, alpha: 0.36)
            )
            context.addPath(outline)
            context.setFillColor(CGColor(gray: 0, alpha: 1))
            context.fillPath()
            context.restoreGState()
        }
        context.addPath(outline)
        context.clip()
        context.draw(source, in: plate)
        if pixels > 32 { drawRim(outline, in: context, plate: plate) }
        return context.makeImage()
    }

    private func drawRim(_ outline: CGPath, in context: CGContext, plate: CGRect) {
        context.addPath(outline)
        context.setLineWidth(6)
        context.replacePathWithStrokedPath()
        context.clip()
        let colors = [0.4, 0.04, 0.14].map { CGColor(gray: 1, alpha: $0) } as CFArray
        guard let gradient = CGGradient(colorsSpace: nil, colors: colors, locations: [0, 0.4, 1]) else { return }
        context.drawLinearGradient(
            gradient, start: CGPoint(x: 512, y: plate.maxY), end: CGPoint(x: 512, y: plate.minY), options: []
        )
    }
}

let root = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
let artworkURL = root.appending(path: "Brand/artwork.png")
guard let source = try NSBitmapImageRep(data: Data(contentsOf: artworkURL))?.cgImage else {
    throw CocoaError(.fileReadCorruptFile)
}

func write(pixels: Int, margin: CGFloat = 100, to path: String) throws {
    guard let image = IconArtwork(source: source, pixels: pixels, margin: margin).image(),
          let data = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
    else { throw CocoaError(.fileWriteUnknown) }
    try data.write(to: root.appending(path: path))
}

for points in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let pixels = points * scale
        let suffix = scale == 2 ? "@2x" : ""
        // One pixel of margin keeps the 16 px plate on the pixel grid.
        try write(
            pixels: pixels, margin: pixels == 16 ? 64 : 100,
            to: "App/Assets.xcassets/AppIcon.appiconset/icon_\(points)x\(points)\(suffix).png"
        )
    }
}

try write(pixels: 1024, to: "Brand/icon.png")
try write(pixels: 256, to: "docs/assets/icon.png")
try write(pixels: 32, margin: 0, to: "docs/assets/favicon.png")
try write(pixels: 180, margin: 0, to: "docs/assets/touch-icon.png")
