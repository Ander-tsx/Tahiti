import CoreGraphics
import TahitiUI

enum IslandMode: Equatable, Sendable {
    case idle
    case activity(leading: CGFloat, trailing: CGFloat)
    case notice(contentWidth: CGFloat)
    case expanded
}

/// Size and corners of the island surface, measured from the top centre of the display.
struct IslandLayout: Equatable, Sendable {
    var size: CGSize
    var topInset: CGFloat = 0
    /// Radius of the inverse corners that blend a notched island into the top edge.
    var flare: CGFloat = 0
    var cornerRadius: CGFloat
}

struct IslandGeometry: Equatable, Sendable {
    enum Style: Equatable, Sendable {
        case notch(CGSize)
        case pill(barHeight: CGFloat)
    }

    static let contentPadding: CGFloat = 16
    static let noticeHeight: CGFloat = 40
    static let noticeWidthRange: ClosedRange<CGFloat> = 180 ... 340
    static let headerHeight: CGFloat = 28
    static let activityPadding: CGFloat = 8

    private static let shadowMargin = CGSize(width: 48, height: 56)
    private static let idlePillWidth: CGFloat = 72
    private static let pillGap: CGFloat = 16
    private static let widthStep: CGFloat = 4

    let screen: ScreenInfo
    let style: Style

    init(screen: ScreenInfo, defaultBarHeight: CGFloat = 24) {
        self.screen = screen
        if let notch = screen.notch {
            style = .notch(notch.size)
        } else {
            style = .pill(barHeight: screen.menuBarHeight >= 20 ? screen.menuBarHeight : defaultBarHeight)
        }
    }

    var isNotched: Bool {
        if case .notch = style { true } else { false }
    }

    var centerX: CGFloat { screen.notch?.midX ?? screen.frame.midX }

    /// Distance from the top of the expanded surface to the module content.
    var contentTop: CGFloat {
        switch style {
        case let .notch(size): max(size.height, Self.headerHeight) + 10
        case .pill: 10 + Self.headerHeight + 10
        }
    }

    func layout(for mode: IslandMode) -> IslandLayout {
        switch style {
        case let .notch(size): notchLayout(for: mode, notch: size)
        case let .pill(barHeight): pillLayout(for: mode, barHeight: barHeight)
        }
    }

    /// Frame of the surface in screen coordinates.
    func frame(of layout: IslandLayout) -> CGRect {
        CGRect(
            x: centerX - layout.size.width / 2,
            y: screen.frame.maxY - layout.topInset - layout.size.height,
            width: layout.size.width,
            height: layout.size.height
        )
    }

    /// The window never resizes: it always has room for the largest surface and its shadow.
    var windowFrame: CGRect {
        let expanded = layout(for: .expanded)
        let width = expanded.size.width + 2 * Self.shadowMargin.width
        let height = expanded.topInset + expanded.size.height + Self.shadowMargin.height
        return CGRect(x: centerX - width / 2, y: screen.frame.maxY - height, width: width, height: height)
    }

    private var expandedSize: CGSize {
        CGSize(
            width: IslandMetrics.contentSize.width + 2 * Self.contentPadding,
            height: contentTop + IslandMetrics.contentSize.height + Self.contentPadding
        )
    }

    private func notchLayout(for mode: IslandMode, notch: CGSize) -> IslandLayout {
        switch mode {
        case .idle:
            return IslandLayout(size: notch, cornerRadius: 10)
        case let .activity(leading, trailing):
            let slot = max(slotWidth(leading), slotWidth(trailing))
            guard slot > 0 else { return notchLayout(for: .idle, notch: notch) }
            let width = notch.width + 2 * (slot + 2 * Self.activityPadding)
            return flared(CGSize(width: width, height: notch.height), flare: 6, cornerRadius: 12)
        case let .notice(contentWidth):
            let width = max(noticeWidth(contentWidth), notch.width + 48)
            return flared(
                CGSize(width: width, height: notch.height + Self.noticeHeight), flare: 8, cornerRadius: 20
            )
        case .expanded:
            return flared(expandedSize, flare: 14, cornerRadius: 28)
        }
    }

    private func pillLayout(for mode: IslandMode, barHeight: CGFloat) -> IslandLayout {
        let height = min(((barHeight - 2) / 2).rounded(.down) * 2, 26)
        let inset = ((barHeight - height) / 2).rounded(.down)
        switch mode {
        case .idle:
            return IslandLayout(
                size: CGSize(width: Self.idlePillWidth, height: height), topInset: inset, cornerRadius: height / 2
            )
        case let .activity(leading, trailing):
            let slots = slotWidth(leading) + slotWidth(trailing)
            let width = max(slots + Self.pillGap + 2 * Self.activityPadding, Self.idlePillWidth)
            return IslandLayout(
                size: CGSize(width: width, height: height), topInset: inset, cornerRadius: height / 2
            )
        case let .notice(contentWidth):
            return IslandLayout(
                size: CGSize(width: noticeWidth(contentWidth), height: Self.noticeHeight),
                topInset: 4, cornerRadius: Self.noticeHeight / 2
            )
        case .expanded:
            return IslandLayout(size: expandedSize, topInset: 6, cornerRadius: 28)
        }
    }

    private func flared(_ body: CGSize, flare: CGFloat, cornerRadius: CGFloat) -> IslandLayout {
        IslandLayout(
            size: CGSize(width: body.width + 2 * flare, height: body.height), flare: flare, cornerRadius: cornerRadius
        )
    }

    private func noticeWidth(_ contentWidth: CGFloat) -> CGFloat {
        min(max(contentWidth.rounded(.up), Self.noticeWidthRange.lowerBound), Self.noticeWidthRange.upperBound)
    }

    /// Rounding up in steps keeps the island still while digits change width.
    private func slotWidth(_ width: CGFloat) -> CGFloat {
        let clamped = min(max(width, 0), IslandMetrics.activitySlotSize.width)
        return (clamped / Self.widthStep).rounded(.up) * Self.widthStep
    }
}
