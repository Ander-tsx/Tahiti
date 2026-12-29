@testable import Mirror
import SwiftUI
import TahitiCore
import TahitiTestSupport
import TahitiUI
import XCTest

@MainActor
final class MirrorModuleTests: XCTestCase {
    private let camera = FakeCameraService()
    private let viewID = UUID()
    private var opened: [URL] = []
    private let front = CameraDevice(id: "front", name: "FaceTime HD Camera", kind: .builtIn)
    private let phone = CameraDevice(id: "phone", name: "iPhone Camera", kind: .continuity)
    private lazy var context = ModuleContext(
        preferences: PreferencesStore(defaults: MemoryDefaults()),
        notices: NoticeCenter(),
        hotKeys: HotKeyCenter(),
        island: IslandState(),
        storageDirectory: FileManager.default.temporaryDirectory
    )
    private lazy var controller = MirrorController(
        context: context, camera: camera, open: { [unowned self] in opened.append($0) }
    )

    private func settle() async {
        for _ in 0 ..< 20 { await Task.yield() }
    }

    private func show() async {
        controller.activate()
        context.island.expand()
        controller.viewAppeared(viewID)
        await settle()
    }

    func testCameraRunsOnlyWhileVisible() async {
        controller.activate()
        await settle()
        XCTAssertEqual(camera.startedIDs, [])
        await show()
        XCTAssertEqual(controller.status, .running)
        XCTAssertEqual(camera.runningDeviceID, "front")
        controller.viewDisappeared(viewID)
        XCTAssertNil(camera.runningDeviceID)
        XCTAssertFalse(camera.isObserving)
        XCTAssertEqual(controller.status, .off)
    }

    func testCollapsingTheIslandStopsTheCameraEvenIfTheViewSurvives() async {
        await show()
        context.island.collapse()
        await settle()
        XCTAssertNil(camera.runningDeviceID)
        context.island.expand()
        await settle()
        XCTAssertEqual(camera.runningDeviceID, "front")
        context.island.collapse()
        await settle()
        XCTAssertNil(camera.runningDeviceID)
    }

    func testDeactivationAndDisplaySleepStopTheCamera() async {
        await show()
        let center = NSWorkspace.shared.notificationCenter
        center.post(name: NSWorkspace.screensDidSleepNotification, object: nil)
        XCTAssertNil(camera.runningDeviceID)
        center.post(name: NSWorkspace.screensDidWakeNotification, object: nil)
        await settle()
        XCTAssertEqual(camera.runningDeviceID, "front")
        controller.deactivate()
        XCTAssertNil(camera.runningDeviceID)
    }

    func testLockingOrSwitchingUserStopsTheCamera() async {
        await show()
        let center = NSWorkspace.shared.notificationCenter
        center.post(name: NSWorkspace.sessionDidResignActiveNotification, object: nil)
        XCTAssertNil(camera.runningDeviceID)
        center.post(name: NSWorkspace.screensDidSleepNotification, object: nil)
        center.post(name: NSWorkspace.screensDidWakeNotification, object: nil)
        await settle()
        XCTAssertNil(camera.runningDeviceID, "Waking the display does not bring the user back")
        center.post(name: NSWorkspace.sessionDidBecomeActiveNotification, object: nil)
        await settle()
        XCTAssertEqual(camera.runningDeviceID, "front")
        controller.deactivate()
    }

    func testOverlappingViewsKeepTheCameraUntilTheLastLeaves() async {
        await show()
        let second = UUID()
        controller.viewAppeared(second)
        controller.viewDisappeared(viewID)
        XCTAssertEqual(controller.status, .running)
        controller.viewDisappeared(second)
        XCTAssertEqual(controller.status, .off)
    }

    func testAnOvertakenStartIsIgnored() async {
        camera.isSlow = true
        await show()
        XCTAssertEqual(controller.status, .starting)
        controller.viewDisappeared(viewID)
        controller.viewAppeared(viewID)
        await settle()
        camera.finishStart(false)
        await settle()
        XCTAssertEqual(controller.status, .starting)
        camera.finishStart(true)
        await settle()
        XCTAssertEqual(controller.status, .running)
    }

    func testDisconnectionFallsBackAndReturnsToThePreferredCamera() async {
        camera.connected = [front, phone]
        await show()
        controller.settings.cameraID = "phone"
        await settle()
        XCTAssertEqual(camera.runningDeviceID, "phone")
        camera.connect([front])
        await settle()
        XCTAssertEqual(camera.runningDeviceID, "front")
        camera.connect([])
        XCTAssertEqual(controller.status, .noCamera)
        XCTAssertNil(camera.runningDeviceID)
        camera.connect([front, phone])
        await settle()
        XCTAssertEqual(camera.runningDeviceID, "phone")
    }

    func testFailuresCanBeRetried() async {
        camera.canStart = false
        await show()
        XCTAssertEqual(controller.status, .failed)
        camera.canStart = true
        controller.retry()
        await settle()
        XCTAssertEqual(controller.status, .running)
        camera.fail()
        XCTAssertEqual(controller.status, .failed)
        XCTAssertNil(camera.runningDeviceID)
    }

    func testPermissionIsRequestedOnlyByTheUser() async {
        camera.access = .notDetermined
        await show()
        XCTAssertEqual(camera.requestCount, 0)
        XCTAssertEqual(camera.startedIDs, [])
        await controller.allowAccess()
        await settle()
        XCTAssertEqual(camera.requestCount, 1)
        XCTAssertEqual(controller.status, .running)
    }

    func testDeniedAccessOpensSystemSettings() async {
        camera.access = .denied
        await show()
        await controller.allowAccess()
        XCTAssertEqual(camera.requestCount, 0)
        XCTAssertEqual(opened.first?.absoluteString.hasSuffix("?Privacy_Camera"), true)
    }

    func testSnapshots() async throws {
        let size = IslandMetrics.contentSize
        camera.access = .notDetermined
        await show()
        try snapshot(MirrorView(controller: controller), size: size, name: "mirror-undetermined")
        camera.access = .denied
        try snapshot(MirrorView(controller: controller), size: size, name: "mirror-denied")
        camera.access = .authorized
        camera.connected = [front, phone, CameraDevice(id: "usb", name: "Studio Display Camera", kind: .external)]
        controller.viewAppeared(viewID)
        await settle()
        try snapshotFitted(MirrorModule(controller: controller), name: "mirror")
        try snapshotWidgets(MirrorModule(controller: controller), name: "mirror")
        let live = HStack(spacing: 12) {
            LiveMirror(controller: controller).frame(width: 131, height: 86)
        }
        try snapshot(live, size: CGSize(width: 155, height: 110), name: "widget-mirror-live")
        for shape in MirrorShape.allCases {
            controller.settings.shape = shape
            try snapshot(MirrorView(controller: controller), size: size, name: "mirror-\(shape.rawValue)")
        }
        camera.fail()
        try snapshot(MirrorView(controller: controller), size: size, name: "mirror-failed")
        camera.connect([])
        try snapshot(MirrorView(controller: controller), size: size, name: "mirror-none")
        controller.deactivate()
    }
}
