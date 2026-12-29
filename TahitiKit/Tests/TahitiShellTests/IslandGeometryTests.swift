@testable import TahitiShell
import TahitiUI
import XCTest

final class IslandGeometryTests: XCTestCase {
    private let pill = IslandGeometry(screen: .plain)
    private let notch = IslandGeometry(screen: .notched)
    private let activity = IslandMode.activity(leading: 20, trailing: 41)

    func testIdleNotchMatchesCameraHousing() {
        let frame = notch.frame(of: notch.layout(for: .idle))
        XCTAssertEqual(frame, CGRect(x: 663, y: 950, width: 185, height: 32))
    }

    func testNotchGrowsEquallyOnBothSides() {
        let layout = notch.layout(for: activity)
        XCTAssertEqual(layout.size.height, 32)
        XCTAssertEqual(layout.size.width - 2 * layout.flare, 185 + 2 * (44 + 16))
        XCTAssertEqual(notch.frame(of: layout).midX, 755.5)
    }

    func testPillStaysInsideMenuBar() {
        for mode in [IslandMode.idle, activity] {
            let frame = pill.frame(of: pill.layout(for: mode))
            XCTAssertGreaterThanOrEqual(frame.minY, 900 - 24)
            XCTAssertLessThan(frame.maxY, 900)
            XCTAssertEqual(frame.midX, 720)
        }
    }

    func testOversizedActivitiesAreClamped() {
        let layout = pill.layout(for: .activity(leading: 500, trailing: 500))
        XCTAssertEqual(layout.size.width, 2 * 64 + 16 + 16)
    }

    func testSmallWidthChangesDoNotMoveTheIsland() {
        XCTAssertEqual(
            pill.layout(for: .activity(leading: 20, trailing: 41)),
            pill.layout(for: .activity(leading: 20, trailing: 43))
        )
    }

    func testExpandedFitsContentAndWindow() {
        for geometry in [pill, notch] {
            let layout = geometry.layout(for: .expanded())
            XCTAssertGreaterThanOrEqual(layout.size.width - 2 * layout.flare, IslandMetrics.contentSize.width)
            XCTAssertGreaterThanOrEqual(
                layout.size.height, geometry.contentTop + IslandMetrics.contentSize.height
            )
            XCTAssertTrue(geometry.windowFrame.contains(geometry.frame(of: layout)))
            XCTAssertEqual(geometry.windowFrame.maxY, geometry.screen.frame.maxY)
        }
    }

    func testExpandedHeightFollowsTheContentWithinLimits() {
        let small = IslandGeometry(screen: ScreenInfo(
            id: 3, frame: CGRect(x: 0, y: 0, width: 800, height: 400), isBuiltIn: true, menuBarHeight: 24
        ))
        XCTAssertEqual(pill.contentHeight(150.2), 151)
        XCTAssertEqual(pill.contentHeight(10), IslandMetrics.contentHeights.lowerBound)
        XCTAssertEqual(pill.contentHeight(9000), IslandMetrics.contentHeights.upperBound)
        XCTAssertLessThan(small.layout(for: .expanded(contentHeight: 9000)).size.height, 300)
        let short = pill.layout(for: .expanded(contentHeight: 100)),
            tall = pill.layout(for: .expanded(contentHeight: 300))
        XCTAssertEqual(tall.size.height - short.size.height, 200)
        XCTAssertEqual(tall.size.width, short.size.width)
        XCTAssertTrue(pill.windowFrame.contains(pill.frame(of: tall)))
    }

    func testShrinkingUnderThePointerKeepsItInside() {
        let tall = pill.layout(for: .expanded(contentHeight: 300)),
            short = pill.layout(for: .expanded(contentHeight: 100))
        let frame = pill.frame(of: tall)
        let low = CGPoint(x: frame.midX, y: frame.minY + 20), high = CGPoint(x: frame.midX, y: frame.maxY - 60)
        let away = CGPoint(x: frame.midX, y: frame.minY - 5)
        var hold = PointerHold()
        XCTAssertEqual(hold.zone(at: low, geometry: pill, layout: short), .outside)
        hold.shrink(from: tall, to: short, geometry: pill, pointer: low)
        XCTAssertEqual(hold.zone(at: low, geometry: pill, layout: short), .margin, "Clicks go to what is below")
        XCTAssertEqual(hold.zone(at: high, geometry: pill, layout: short), .surface)
        XCTAssertEqual(hold.zone(at: low, geometry: pill, layout: short), .outside, "Coming back ends the hold")
        hold.shrink(from: tall, to: short, geometry: pill, pointer: low)
        XCTAssertEqual(hold.zone(at: away, geometry: pill, layout: short), .outside)
        XCTAssertEqual(hold.zone(at: low, geometry: pill, layout: short), .outside)
    }

    func testCaptionsHangBelowTheActivity() {
        for geometry in [pill, notch] {
            let plain = geometry.layout(for: .activity(leading: 24, trailing: 24, hasCaption: false))
            let captioned = geometry.layout(for: .activity(leading: 24, trailing: 24, hasCaption: true))
            XCTAssertEqual(captioned.size.height, plain.size.height + IslandGeometry.captionSize.height)
            XCTAssertGreaterThanOrEqual(captioned.size.width, IslandGeometry.captionSize.width)
            XCTAssertTrue(geometry.windowFrame.contains(geometry.frame(of: captioned)))
        }
    }

    func testNotchedSurfacesTouchTheTopEdge() {
        for mode in [IslandMode.idle, activity, .notice(contentWidth: 200), .expanded()] {
            XCTAssertEqual(notch.layout(for: mode).topInset, 0)
        }
    }

    func testHiddenMenuBarFallsBackToDefaultHeight() {
        var screen = ScreenInfo.plain
        screen.menuBarHeight = 0
        XCTAssertEqual(IslandGeometry(screen: screen).style, .pill(barHeight: 24))
    }

    func testDrawnNotchHangsFromTheTopEdge() {
        var appearance = IslandAppearance(theme: .notch)
        appearance.notch.width = 240
        let geometry = IslandGeometry(screen: .plain, appearance: appearance)
        XCTAssertTrue(geometry.isAttached)
        XCTAssertFalse(geometry.hasCameraHousing)
        for mode in [IslandMode.idle, activity, .notice(contentWidth: 200), .expanded()] {
            let layout = geometry.layout(for: mode)
            XCTAssertEqual(geometry.frame(of: layout).maxY, 900)
            XCTAssertGreaterThanOrEqual(layout.size.width - 2 * layout.flare, 240)
            XCTAssertTrue(geometry.windowFrame.contains(geometry.frame(of: layout)))
        }
    }

    func testPillFollowsItsAppearance() {
        var appearance = IslandAppearance()
        appearance.pill = PillAppearance(width: 120, height: 36, roundness: 0.5, offset: 24, panelRadius: 10)
        let geometry = IslandGeometry(screen: .plain, appearance: appearance)
        XCTAssertEqual(
            geometry.layout(for: .idle),
            IslandLayout(size: CGSize(width: 120, height: 36), topInset: 24, cornerRadius: 9)
        )
        XCTAssertEqual(geometry.layout(for: .expanded()).cornerRadius, 10)
        XCTAssertTrue(geometry.windowFrame.contains(geometry.frame(of: geometry.layout(for: .expanded()))))
    }

    func testCameraHousingIgnoresThemeAndClosedSize() {
        var appearance = IslandAppearance(theme: .pill)
        appearance.notch.width = 320
        let geometry = IslandGeometry(screen: .notched, appearance: appearance)
        XCTAssertTrue(geometry.hasCameraHousing)
        XCTAssertEqual(geometry.layout(for: .idle).size, CGSize(width: 185, height: 32))
    }

    func testAppearanceSurvivesMissingAndOutOfRangeValues() throws {
        let data = Data(#"{"appearance":{"theme":"notch","notch":{"width":9000},"pill":{"theme":1}}}"#.utf8)
        let appearance = try JSONDecoder().decode(ShellSettings.self, from: data).appearance
        XCTAssertEqual(appearance.theme, .notch)
        XCTAssertEqual(appearance.notch.width, NotchAppearance.widthRange.upperBound)
        XCTAssertEqual(appearance.notch.height, NotchAppearance().height)
        XCTAssertEqual(appearance.pill, PillAppearance())
    }

    func testDisplayWithOffsetOrigin() {
        var screen = ScreenInfo.plain
        screen.frame.origin = CGPoint(x: -1440, y: 300)
        let geometry = IslandGeometry(screen: screen)
        XCTAssertEqual(geometry.frame(of: geometry.layout(for: .idle)).midX, -720)
        XCTAssertEqual(geometry.windowFrame.maxY, 1200)
    }

    func testDisplayPreference() {
        var external = ScreenInfo.plain
        external.id = 3
        external.isBuiltIn = false
        external.frame.origin.x = 1512
        let screens = [external, ScreenInfo.notched]
        let pointer = CGPoint(x: 100, y: 982)
        XCTAssertEqual(screens.preferred(.menuBar, pointer: pointer)?.id, 3)
        XCTAssertEqual(screens.preferred(.builtIn, pointer: pointer)?.id, 2)
        XCTAssertEqual(screens.preferred(.pointer, pointer: pointer)?.id, 2)
        XCTAssertEqual([external].preferred(.builtIn, pointer: pointer)?.id, 3)
        XCTAssertNil([ScreenInfo]().preferred(.menuBar, pointer: pointer))
    }
}

final class IslandHitTesterTests: XCTestCase {
    private func zone(_ screen: ScreenInfo, _ mode: IslandMode, _ point: (CGFloat, CGFloat)) -> IslandHitTester.Zone {
        let geometry = IslandGeometry(screen: screen)
        let tester = IslandHitTester(geometry: geometry, layout: geometry.layout(for: mode))
        return tester.zone(at: CGPoint(x: point.0, y: point.1))
    }

    func testClosedPill() {
        XCTAssertEqual(zone(.plain, .idle, (720, 888)), .surface)
        XCTAssertEqual(zone(.plain, .idle, (720, 900)), .margin)
        XCTAssertEqual(zone(.plain, .idle, (640, 888)), .outside)
        XCTAssertEqual(zone(.plain, .idle, (720, 800)), .outside)
    }

    func testRoundedCornersLetClicksThrough() {
        let geometry = IslandGeometry(screen: .plain)
        let frame = geometry.frame(of: geometry.layout(for: .expanded()))
        XCTAssertEqual(zone(.plain, .expanded(), (frame.minX + 2, frame.minY + 2)), .outside)
        XCTAssertEqual(zone(.plain, .expanded(), (frame.midX, frame.minY + 2)), .surface)
    }

    func testNotchReachesTheVeryTop() {
        XCTAssertEqual(zone(.notched, .idle, (755, 982)), .surface)
        XCTAssertEqual(zone(.notched, .idle, (755, 951)), .surface)
        XCTAssertEqual(zone(.notched, .idle, (600, 982)), .outside)
    }
}
