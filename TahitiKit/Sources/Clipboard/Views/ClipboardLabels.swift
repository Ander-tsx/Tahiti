import SwiftUI

extension ClipboardFilter {
    var title: LocalizedStringKey {
        switch self {
        case .all: "All"
        case .pinned: "Pinned"
        case .text: "Text"
        case .links: "Links"
        case .images: "Images"
        case .files: "Files"
        case .colors: "Colors"
        }
    }

    var symbolName: String {
        switch self {
        case .all: "square.stack.fill"
        case .pinned: "pin.fill"
        case .text: "text.alignleft"
        case .links: "link"
        case .images: "photo"
        case .files: "doc"
        case .colors: "paintpalette"
        }
    }
}

extension ClipboardItem {
    var symbolName: String {
        switch kind {
        case .text: "text.alignleft"
        case .richText: "textformat"
        case .link: "link"
        case .color: "paintpalette"
        case .image: "photo"
        case .file: "doc"
        }
    }

    var accessibilityTitle: String {
        switch kind {
        case .text, .richText: String(localized: "Text: \(String(text.prefix(120)))")
        case .link: String(localized: "Link: \(text)")
        case .color: String(localized: "Color: \(text)")
        case .image: String(localized: "Image, \(dimensions)")
        case .file: String(localized: "Files: \(text)")
        }
    }

    var dimensions: String {
        pixelSize.map { "\($0.width) × \($0.height)" } ?? ""
    }
}
