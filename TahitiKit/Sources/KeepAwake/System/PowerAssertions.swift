import Foundation
import IOKit.pwr_mgt

final class PowerAssertions: AssertionHolding {
    private var systemAssertion: IOPMAssertionID?
    private var displayAssertion: IOPMAssertionID?

    func hold(keepsDisplayOn: Bool) -> Bool {
        if systemAssertion == nil {
            systemAssertion = create(
                kIOPMAssertPreventUserIdleSystemSleep, name: String(localized: "Tahiti is keeping this Mac awake")
            )
        }
        if !keepsDisplayOn {
            release(&displayAssertion)
        } else if displayAssertion == nil {
            displayAssertion = create(
                kIOPMAssertPreventUserIdleDisplaySleep, name: String(localized: "Tahiti is keeping the display on")
            )
        }
        return systemAssertion != nil && (displayAssertion != nil) == keepsDisplayOn
    }

    func release() {
        release(&systemAssertion)
        release(&displayAssertion)
    }

    private func create(_ type: String, name: String) -> IOPMAssertionID? {
        var id = IOPMAssertionID(0)
        let status = IOPMAssertionCreateWithName(
            type as CFString, IOPMAssertionLevel(kIOPMAssertionLevelOn), name as CFString, &id
        )
        return status == kIOReturnSuccess ? id : nil
    }

    private func release(_ assertion: inout IOPMAssertionID?) {
        if let assertion { IOPMAssertionRelease(assertion) }
        assertion = nil
    }
}
