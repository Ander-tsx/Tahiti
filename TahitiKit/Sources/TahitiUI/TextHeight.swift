import AppKit

public enum TextHeight {
    /// No island is high enough for more characters than this.
    private static let sampleLength = 2000

    public static func of(_ text: String, width: CGFloat, fontSize: CGFloat) -> CGFloat {
        // The space gives a trailing empty line its height.
        let sample = NSAttributedString(
            string: text.prefix(sampleLength) + " ", attributes: [.font: NSFont.systemFont(ofSize: fontSize)]
        )
        let limit = CGSize(width: width, height: .greatestFiniteMagnitude)
        return sample.boundingRect(with: limit, options: [.usesLineFragmentOrigin, .usesFontLeading]).height
            .rounded(.up)
    }
}
