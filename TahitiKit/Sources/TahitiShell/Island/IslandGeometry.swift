import CoreGraphics
import TahitiUI

enum IslandMode: Equatable, Sendable {
    case idle
    case activity(leading: CGFloat, trailing: CGFloat, hasCaption: Bool = false)
    case notice(contentWidth: CGFloat)
    case expanded(contentHeight: CGFloat = IslandMetrics.contentSize.height)
}

/// Size and corners of the island surface, measured from the top centre of the display.
struct IslandLayout: Equatable, Sendable {
    var size: CGSize
    var topInset: CGFloat = 0
    /// Radius of the inverse corners that blend an attached island into the top edge.
    var flare: CGFloat = 0
    var cornerRadius: CGFloat
}

struct IslandGeometry: Equatable, Sendable {
    enum Style: Equatable, Sendable {
        /// Attached to the physical camera housing, whose size is fixed.
        case housing(CGSize)
        /// Attached to the top edge.
        case notch
        case pill(barHeight: CGFloat)
    }

    static let contentPadding: CGFloat = 16
    static let noticeHeight: CGFloat = 40
    static let noticeWidthRange: ClosedRange<CGFloat> = 180 ... 340
    static let headerHeight: CGFloat = 28
    static let activityPadding: CGFloat = 8
    /// Constant, so that the island stays still while its caption changes.
    static let captionSize = CGSize(width: 380, height: 24)

    private static let shadowMargin = CGSize(width: 48, height: 56)
    private static let pillGap: CGFloat = 16
    private static let widthStep: CGFloat = 4

    let screen: ScreenInfo
    let appearance: IslandAppearance
    let style: Style

    init(screen: ScreenInfo, appearance: IslandAppearance = IslandAppearance(), defaultBarHeight: CGFloat = 24) {
        self.screen = screen
        self.appearance = appearance
        if let notch = screen.notch {
            style = .housing(notch.size)
        } else if appearance.theme == .notch {
            style = .notch
        } else {
            style = .pill(barHeight: screen.menuBarHeight >= 20 ? screen.menuBarHeight : defaultBarHeight)
        }
    }

    var hasCameraHousing: Bool {
        if case .housing = style { true } else { false }
    }

    var isAttached: Bool {
        if case .pill = style { false } else { true }
    }

    var centerX: CGFloat { screen.notch?.midX ?? screen.frame.midX }

    /// Distance from the top of the expanded surface to the module content.
    var contentTop: CGFloat {
        switch style {
        case let .housing(size): max(size.height, Self.headerHeight) + 10
        case .notch, .pill: 10 + Self.headerHeight + 10
        }
    }

    func layout(for mode: IslandMode) -> IslandLayout {
        let layout = switch style {
        case let .housing(size): housingLayout(for: mode, housing: size)
        case .notch: notchLayout(for: mode)
        case let .pill(barHeight): pillLayout(for: mode, barHeight: barHeight)
        }
        guard case .activity(_, _, hasCaption: true) = mode else { return layout }
        return captioned(layout)
    }

    private func captioned(_ layout: IslandLayout) -> IslandLayout {
        var layout = layout
        layout.size.width = max(layout.size.width, Self.captionSize.width + 2 * layout.flare)
        layout.size.height += Self.captionSize.height
        layout.cornerRadius = max(layout.cornerRadius, 14)
        return layout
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
        let expanded = largestLayout
        let width = expanded.size.width + 2 * Self.shadowMargin.width
        let height = expanded.topInset + expanded.size.height + Self.shadowMargin.height
        return CGRect(x: centerX - width / 2, y: screen.frame.maxY - height, width: width, height: height)
    }

    var largestLayout: IslandLayout { layout(for: .expanded(contentHeight: .infinity)) }

    /// The height a module gets, which small displays limit further.
    func contentHeight(_ wanted: CGFloat) -> CGFloat {
        let limits = IslandMetrics.contentHeights
        let room = (screen.frame.height * 0.7 - contentTop - Self.contentPadding).rounded(.down)
        return max(min(wanted.rounded(.up), limits.upperBound, room), limits.lowerBound)
    }

    private func expandedSize(_ wantedHeight: CGFloat) -> CGSize {
        CGSize(
            width: IslandMetrics.contentSize.width + 2 * Self.contentPadding,
            height: contentTop + contentHeight(wantedHeight) + Self.contentPadding
        )
    }

    private func housingLayout(for mode: IslandMode, housing: CGSize) -> IslandLayout {
        let notch = appearance.notch
        switch mode {
        case .idle:
            return IslandLayout(size: housing, cornerRadius: 10)
        case let .activity(leading, trailing, _):
            let slot = max(slotWidth(leading), slotWidth(trailing))
            guard slot > 0 else { return housingLayout(for: .idle, housing: housing) }
            let width = housing.width + 2 * (slot + 2 * Self.activityPadding)
            return flared(
                CGSize(width: width, height: housing.height), flare: notch.flare, cornerRadius: notch.cornerRadius
            )
        case let .notice(contentWidth):
            let width = max(noticeWidth(contentWidth), housing.width + 48)
            return noticeLayout(CGSize(width: width, height: housing.height + Self.noticeHeight))
        case let .expanded(height):
            return flared(expandedSize(height), flare: 2 * notch.flare, cornerRadius: notch.panelRadius)
        }
    }

    private func notchLayout(for mode: IslandMode) -> IslandLayout {
        let notch = appearance.notch
        let idle = flared(
            CGSize(width: notch.width, height: notch.height), flare: notch.flare, cornerRadius: notch.cornerRadius
        )
        switch mode {
        case .idle:
            return idle
        case let .activity(leading, trailing, _):
            var layout = idle
            layout.size.width = max(idle.size.width, activityWidth(leading, trailing) + 2 * notch.flare)
            return layout
        case let .notice(contentWidth):
            return noticeLayout(CGSize(
                width: max(noticeWidth(contentWidth), notch.width), height: max(notch.height, Self.noticeHeight)
            ))
        case let .expanded(height):
            return flared(expandedSize(height), flare: 2 * notch.flare, cornerRadius: notch.panelRadius)
        }
    }

    private func noticeLayout(_ size: CGSize) -> IslandLayout {
        flared(size, flare: appearance.notch.flare, cornerRadius: min(2 * appearance.notch.cornerRadius, 20))
    }

    private func pillLayout(for mode: IslandMode, barHeight: CGFloat) -> IslandLayout {
        let pill = appearance.pill
        let idle = IslandLayout(
            size: CGSize(width: pill.width, height: pill.height),
            topInset: max(((barHeight - pill.height) / 2).rounded(.down), 0) + pill.offset,
            cornerRadius: pill.height / 2 * pill.roundness
        )
        switch mode {
        case .idle:
            return idle
        case let .activity(leading, trailing, _):
            var layout = idle
            layout.size.width = max(pill.width, activityWidth(leading, trailing))
            return layout
        case let .notice(contentWidth):
            return IslandLayout(
                size: CGSize(width: max(noticeWidth(contentWidth), pill.width), height: Self.noticeHeight),
                topInset: 4 + pill.offset, cornerRadius: Self.noticeHeight / 2 * pill.roundness
            )
        case let .expanded(height):
            return IslandLayout(size: expandedSize(height), topInset: 6 + pill.offset, cornerRadius: pill.panelRadius)
        }
    }

    private func activityWidth(_ leading: CGFloat, _ trailing: CGFloat) -> CGFloat {
        slotWidth(leading) + slotWidth(trailing) + Self.pillGap + 2 * Self.activityPadding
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
