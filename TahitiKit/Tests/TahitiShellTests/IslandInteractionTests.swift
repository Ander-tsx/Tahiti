@testable import TahitiShell
import XCTest

final class IslandInteractionTests: XCTestCase {
    private var interaction = IslandInteraction()

    private func send(_ events: IslandInteraction.Event...) -> [IslandInteraction.Command] {
        events.map { interaction.handle($0) }.last ?? []
    }

    func testHoverOpensAfterDelay() {
        XCTAssertEqual(send(.pointerEntered), [.startOpenDelay])
        XCTAssertFalse(interaction.isOpen)
        XCTAssertEqual(send(.delayElapsed), [.cancelDelay, .expand])
        XCTAssertTrue(interaction.isOpen)
        XCTAssertFalse(interaction.wasOpenedDeliberately)
    }

    func testPassingByDoesNotOpen() {
        XCTAssertEqual(send(.pointerEntered, .pointerExited), [.cancelDelay])
        XCTAssertEqual(send(.delayElapsed), [])
        XCTAssertEqual(interaction.phase, .closed)
    }

    func testLeavingClosesAfterGrace() {
        XCTAssertEqual(send(.pointerEntered, .delayElapsed, .pointerExited), [.startCloseDelay])
        XCTAssertTrue(interaction.isOpen)
        XCTAssertEqual(send(.delayElapsed), [.cancelDelay, .collapse])
        XCTAssertEqual(interaction.phase, .closed)
    }

    func testReturningDuringGraceKeepsItOpen() {
        XCTAssertEqual(send(.pointerEntered, .delayElapsed, .pointerExited, .pointerEntered), [.cancelDelay])
        XCTAssertEqual(interaction.phase, .open)
    }

    func testClickModeIgnoresHover() {
        interaction.opensOnHover = false
        XCTAssertEqual(send(.pointerEntered), [])
        XCTAssertEqual(send(.islandClicked), [.cancelDelay, .expand])
        XCTAssertTrue(interaction.wasOpenedDeliberately)
        XCTAssertEqual(send(.pointerExited), [.startCloseDelay])
    }

    func testDraggedItemsOpenItInClickMode() {
        interaction.opensOnHover = false
        XCTAssertEqual(send(.dragEntered), [.startOpenDelay])
        XCTAssertEqual(send(.delayElapsed), [.cancelDelay, .expand])
        XCTAssertFalse(interaction.wasOpenedDeliberately)
    }

    func testClickSkipsHoverDelay() {
        XCTAssertEqual(send(.pointerEntered, .islandClicked), [.cancelDelay, .expand])
    }

    func testClickInsideMakesHoveredIslandDeliberate() {
        XCTAssertEqual(send(.pointerEntered, .delayElapsed, .islandClicked), [])
        XCTAssertTrue(interaction.wasOpenedDeliberately)
    }

    func testClickDuringGraceStopsClosing() {
        XCTAssertEqual(send(.pointerEntered, .delayElapsed, .pointerExited, .islandClicked), [.cancelDelay])
        XCTAssertEqual(interaction.phase, .open)
    }

    func testShortcutKeepsItOpenUntilPointerVisits() {
        XCTAssertEqual(send(.openedExternally), [.cancelDelay])
        XCTAssertEqual(send(.pointerExited), [])
        XCTAssertEqual(interaction.phase, .open)
        XCTAssertEqual(send(.pointerEntered, .pointerExited), [.startCloseDelay])
    }

    func testShortcutDuringGraceStopsClosing() {
        XCTAssertEqual(send(.pointerEntered, .delayElapsed, .pointerExited, .openedExternally), [.cancelDelay])
        XCTAssertEqual(interaction.phase, .open)
        XCTAssertTrue(interaction.awaitsPointer)
    }

    func testEscapeAndOutsideClickClose() {
        XCTAssertEqual(send(.openedExternally, .escapePressed), [.cancelDelay, .collapse])
        XCTAssertEqual(send(.openedExternally, .outsideClicked), [.cancelDelay, .collapse])
        XCTAssertEqual(send(.outsideClicked), [.cancelDelay])
    }

    func testDoesNotReopenUnderRestingPointer() {
        XCTAssertEqual(send(.pointerEntered, .delayElapsed, .escapePressed), [.cancelDelay, .collapse])
        XCTAssertEqual(interaction.phase, .closed)
        XCTAssertEqual(send(.pointerExited), [])
        XCTAssertEqual(send(.pointerEntered), [.startOpenDelay])
    }

    func testHoldKeepsItOpen() {
        XCTAssertEqual(send(.pointerEntered, .delayElapsed, .holdChanged(true), .pointerExited), [])
        XCTAssertEqual(send(.holdChanged(false)), [.startCloseDelay])
        XCTAssertEqual(send(.holdChanged(true)), [.cancelDelay])
        XCTAssertEqual(interaction.phase, .open)
    }

    func testExternalCloseNeedsNoCollapse() {
        XCTAssertEqual(send(.openedExternally, .closedExternally), [.cancelDelay])
        XCTAssertEqual(interaction.phase, .closed)
        XCTAssertFalse(interaction.wasOpenedDeliberately)
    }
}
