import AppKit
import ImageIO
import UniformTypeIdentifiers

struct ImageConverter {
    /// Vector images have no size in pixels, so small ones are drawn larger.
    private static let vectorSide: CGFloat = 1024

    let job: ConversionJob

    func run() throws -> [URL] {
        let destination = job.destination()
        try write(to: destination)
        return [destination]
    }

    func write(to destination: URL) throws {
        let (image, properties) = try load()
        switch job.format {
        case .pdf: try Self.writePDF([image], to: destination)
        case .ico: try Self.write(Self.squares(of: image, [16, 32, 48, 128, 256]), as: .ico, to: destination)
        case .icns: try Self.write(Self.squares(of: image, [16, 32, 128, 256, 512, 1024]), as: .icns, to: destination)
        default: try Self.write(image, properties, format: job.format, quality: job.quality, to: destination)
        }
    }

    private func load() throws -> (CGImage, [CFString: Any]) {
        guard let source = CGImageSourceCreateWithURL(job.source as CFURL, nil),
              CGImageSourceGetCount(source) > 0
        else {
            return try (drawVector(), [:])
        }
        let index = CGImageSourceGetPrimaryImageIndex(source)
        var properties = CGImageSourceCopyPropertiesAtIndex(source, index, nil) as? [CFString: Any] ?? [:]
        let width = properties[kCGImagePropertyPixelWidth] as? Int ?? 0
        let height = properties[kCGImagePropertyPixelHeight] as? Int ?? 0
        // A full-size "thumbnail" is the picture with its rotation already applied.
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceThumbnailMaxPixelSize: max(width, height, 1),
        ]
        guard let image = CGImageSourceCreateThumbnailAtIndex(source, index, options as CFDictionary) else {
            throw ConversionError.unreadable
        }
        properties[kCGImagePropertyOrientation] = 1
        if var tiff = properties[kCGImagePropertyTIFFDictionary] as? [CFString: Any] {
            tiff[kCGImagePropertyTIFFOrientation] = 1
            properties[kCGImagePropertyTIFFDictionary] = tiff
        }
        return (image, properties)
    }

    private func drawVector() throws -> CGImage {
        guard let image = NSImage(contentsOf: job.source), image.size.width > 0, image.size.height > 0 else {
            throw ConversionError.unreadable
        }
        let scale = max(Self.vectorSide / max(image.size.width, image.size.height), 1)
        let size = CGSize(width: (image.size.width * scale).rounded(), height: (image.size.height * scale).rounded())
        return try Self.draw(size: size) { context in
            NSGraphicsContext.saveGraphicsState()
            NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
            image.draw(in: CGRect(origin: .zero, size: size))
            NSGraphicsContext.restoreGraphicsState()
        }
    }

    static func write(
        _ image: CGImage, _ properties: [CFString: Any] = [:], format: FileFormat, quality: Quality, to url: URL
    ) throws {
        guard let type = UTType(filenameExtension: format.fileExtension) else { throw ConversionError.notWritable }
        var properties = properties
        properties[kCGImageDestinationLossyCompressionQuality] = quality.pick(0.6, 0.82, 0.95)
        let losesAlpha = format == .jpeg || format == .bmp
        try write([losesAlpha ? opaque(image) : image], as: type, properties: properties, to: url)
    }

    static func writePDF(_ images: [CGImage], to url: URL) throws {
        guard let context = CGContext(url as CFURL, mediaBox: nil, nil) else { throw ConversionError.notWritable }
        for image in images {
            var box = CGRect(x: 0, y: 0, width: image.width, height: image.height)
            context.beginPage(mediaBox: &box)
            context.draw(image, in: box)
            context.endPage()
        }
        context.closePDF()
    }

    private static func write(
        _ images: [CGImage], as type: UTType, properties: [CFString: Any] = [:], to url: URL
    ) throws {
        let name = type.identifier as CFString
        guard let destination = CGImageDestinationCreateWithURL(url as CFURL, name, images.count, nil) else {
            throw ConversionError.notWritable
        }
        for image in images {
            var properties = properties
            if type == .icns, image.width == 1024 {
                // Icons only hold this size as the Retina version of 512.
                properties[kCGImagePropertyDPIWidth] = 144
                properties[kCGImagePropertyDPIHeight] = 144
            }
            CGImageDestinationAddImage(destination, image, properties as CFDictionary)
        }
        guard CGImageDestinationFinalize(destination) else { throw ConversionError.notWritable }
    }

    /// Transparent areas would turn black in formats without transparency.
    private static func opaque(_ image: CGImage) throws -> CGImage {
        guard ![.none, .noneSkipFirst, .noneSkipLast].contains(image.alphaInfo) else { return image }
        let size = CGSize(width: image.width, height: image.height)
        return try draw(size: size, alpha: .noneSkipLast) { context in
            context.setFillColor(.white)
            context.fill(CGRect(origin: .zero, size: size))
            context.draw(image, in: CGRect(origin: .zero, size: size))
        }
    }

    private static func squares(of image: CGImage, _ sides: [Int]) throws -> [CGImage] {
        let longest = CGFloat(max(image.width, image.height))
        return try sides.map { side in
            let scale = CGFloat(side) / longest
            let size = CGSize(width: CGFloat(image.width) * scale, height: CGFloat(image.height) * scale)
            let origin = CGPoint(x: (CGFloat(side) - size.width) / 2, y: (CGFloat(side) - size.height) / 2)
            return try draw(size: CGSize(width: side, height: side)) {
                $0.interpolationQuality = .high
                $0.draw(image, in: CGRect(origin: origin, size: size))
            }
        }
    }

    static func draw(
        size: CGSize, alpha: CGImageAlphaInfo = .premultipliedLast, _ body: (CGContext) -> Void
    ) throws -> CGImage {
        guard let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(
                  data: nil, width: Int(size.width), height: Int(size.height), bitsPerComponent: 8, bytesPerRow: 0,
                  space: space, bitmapInfo: alpha.rawValue
              )
        else { throw ConversionError.notWritable }
        body(context)
        guard let image = context.makeImage() else { throw ConversionError.notWritable }
        return image
    }
}
