import AppKit
import TahitiUI

enum NoticeMetrics {
    static let titleSize: CGFloat = 12
    static let detailSize: CGFloat = 11
    static let symbolWidth: CGFloat = 22
    static let spacing: CGFloat = 9
    static let leadingPadding: CGFloat = 13
    static let trailingPadding: CGFloat = 19
    private static let levelTextWidth: CGFloat = 176

    static func width(of notice: Notice) -> CGFloat {
        let title = width(notice.title, size: titleSize, weight: .semibold)
        let detail = notice.detail.map { width($0, size: detailSize, weight: .regular) } ?? 0
        let text = notice.level == nil ? max(title, detail) : max(title + 12 + detail, levelTextWidth)
        return leadingPadding + symbolWidth + spacing + text.rounded(.up) + 2 + trailingPadding
    }

    private static func width(_ text: String, size: CGFloat, weight: NSFont.Weight) -> CGFloat {
        let font = NSFont.systemFont(ofSize: size, weight: weight)
        return (text as NSString).size(withAttributes: [.font: font]).width
    }
}
