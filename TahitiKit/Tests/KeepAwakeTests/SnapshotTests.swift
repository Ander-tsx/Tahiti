@testable import KeepAwake
import SwiftUI
import TahitiTestSupport
import TahitiUI
import XCTest

@MainActor
final class SnapshotTests: XCTestCase {
    private var settings: AwakeSettings {
        var settings = AwakeSettings()
        settings.allowsClosedLid = true
        return settings
    }

    func testContentSnapshots() throws {
        let harness = Harness()
        harness.clock.now = Date()
        harness.apps.runningApps = [.finder, .safari, .terminal]
        let module = harness.makeActiveModule(settings)
        try snap(module, "awake-off")
        module.controller.start(.duration(2 * 3600))
        try snap(module, "awake-timed")
        try snapshotWidgets(module, name: "awake")
        module.controller.start(.until(PlanStep.firstTime(after: Date())))
        try snap(module, "awake-until")
        module.controller.start(.whileRunning([.safari, .terminal]))
        try snap(module, "awake-apps")
        module.controller.toggleClosedLid()
        harness.sleepSetting.outcome = .cancelled
        module.controller.toggle()
        try snap(module, "awake-restore")
        try snapshot(
            module.makeSettingsView(),
            size: CGSize(width: 480, height: 1000),
            name: "awake-settings",
            background: Color(nsColor: .windowBackgroundColor)
        )
    }

    func testActivitySnapshots() throws {
        let harness = Harness()
        harness.clock.now = Date()
        harness.apps.runningApps = [.safari]
        let module = harness.makeActiveModule()
        let plans: [AwakeSession.Plan] = [.indefinite, .duration(84 * 60), .whileRunning([.safari])]
        for (index, plan) in plans.enumerated() {
            module.controller.start(plan)
            let activity = try XCTUnwrap(module.liveActivity)
            let view = HStack {
                activity.leading
                Spacer()
                activity.trailing
            }
            .padding(.horizontal, 12)
            try snapshot(view, size: CGSize(width: 240, height: 32), name: "awake-activity-\(index)")
        }
    }

    private func snap(_ module: KeepAwakeModule, _ name: String) throws {
        try snapshot(module.makeContentView(), size: IslandMetrics.contentSize, name: name)
    }
}
