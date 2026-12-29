import CoreGraphics
import Foundation
import ImageIO
import SwiftUI

/// A downsampled cover. `CGImage` is immutable, so sharing it across threads is safe.
struct Artwork: Equatable, @unchecked Sendable {
    static let maximumPixelSize = 400

    let id: Int
    let image: CGImage
    let tint: ArtworkTint

    init?(data: Data, id: Int) {
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: Self.maximumPixelSize,
        ]
        guard let source = CGImageSourceCreateWithData(data as CFData, nil),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
        else { return nil }
        self.id = id
        self.image = image
        tint = ArtworkTint(image: image)
    }

    static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }
}

/// The most prominent hue of a cover, softened for use on the black island.
struct ArtworkTint: Equatable, Sendable {
    static let neutral = ArtworkTint(hue: 0, saturation: 0, brightness: 0.7)

    let hue: Double
    let saturation: Double
    let brightness: Double

    var color: Color { Color(hue: hue, saturation: saturation, brightness: brightness) }

    init(hue: Double, saturation: Double, brightness: Double) {
        self.hue = hue
        self.saturation = saturation
        self.brightness = brightness
    }

    init(image: CGImage) {
        self = Self.dominant(in: Self.pixels(of: image)) ?? .neutral
    }

    private static let sampleSide = 24

    private static func pixels(of image: CGImage) -> [UInt8] {
        var pixels = [UInt8](repeating: 0, count: sampleSide * sampleSide * 4)
        pixels.withUnsafeMutableBytes { buffer in
            let context = CGContext(
                data: buffer.baseAddress,
                width: sampleSide,
                height: sampleSide,
                bitsPerComponent: 8,
                bytesPerRow: sampleSide * 4,
                space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
            )
            context?.interpolationQuality = .medium
            context?.draw(image, in: CGRect(x: 0, y: 0, width: sampleSide, height: sampleSide))
        }
        return pixels
    }

    /// Averaging every pixel turns colorful covers grey, so colors vote for a hue and only the winner is averaged.
    private static func dominant(in pixels: [UInt8]) -> ArtworkTint? {
        var buckets = [Bucket](repeating: Bucket(), count: 12)
        for offset in stride(from: 0, to: pixels.count, by: 4) {
            let color = HSB(red: pixels[offset], green: pixels[offset + 1], blue: pixels[offset + 2])
            let weight = color.saturation * color.saturation * color.brightness
            let index = min(buckets.count - 1, Int(color.hue * Double(buckets.count)))
            buckets[index].add(color, weight: weight)
        }
        guard let winner = buckets.max(by: { $0.weight < $1.weight }), winner.weight > 4 else { return nil }
        return ArtworkTint(
            hue: winner.hue / winner.weight,
            saturation: min(0.7, winner.saturation / winner.weight),
            brightness: max(0.75, winner.brightness / winner.weight)
        )
    }

    private struct Bucket {
        var weight = 0.0
        var hue = 0.0
        var saturation = 0.0
        var brightness = 0.0

        mutating func add(_ color: HSB, weight: Double) {
            self.weight += weight
            hue += color.hue * weight
            saturation += color.saturation * weight
            brightness += color.brightness * weight
        }
    }
}

private struct HSB {
    let hue: Double
    let saturation: Double
    let brightness: Double

    init(red: UInt8, green: UInt8, blue: UInt8) {
        let (red, green, blue) = (Double(red) / 255, Double(green) / 255, Double(blue) / 255)
        let high = max(red, green, blue)
        let range = high - min(red, green, blue)
        brightness = high
        saturation = high > 0 ? range / high : 0
        guard range > 0 else {
            hue = 0
            return
        }
        let sector = if high == red {
            (green - blue) / range
        } else if high == green {
            (blue - red) / range + 2
        } else {
            (red - green) / range + 4
        }
        hue = (sector < 0 ? sector + 6 : sector) / 6
    }
}
