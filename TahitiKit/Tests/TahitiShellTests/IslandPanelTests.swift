import SwiftUI
@testable import TahitiShell
import XCTest

@MainActor
final class IslandPanelTests: XCTestCase {
    func testTextFieldsNeedThePanelToTakeTheKeyboard() {
        let panel = IslandPanel(rootView: Color.clear)
        let field = NSTextField(string: "")
        panel.contentView?.addSubview(field)
        XCTAssertFalse(panel.makeFirstResponder(field))
        XCTAssertTrue(panel.makeFirstResponder(nil))
    }

    /// A text field that changes superview loses the keyboard.
    func testContentStaysInPlaceWhenItsTransitionEnds() async throws {
        let model = ProbeModel()
        let hosting = NSHostingView(rootView: ProbeHost(model: model))
        hosting.frame = CGRect(x: 0, y: 0, width: 200, height: 100)
        let window = NSWindow(contentRect: hosting.frame, styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = hosting
        hosting.layoutSubtreeIfNeeded()
        withAnimation { model.isShown = true }
        try await Task.sleep(for: .milliseconds(700))
        XCTAssertEqual(model.probe.arrivals, 1)
    }
}

@MainActor
@Observable
private final class ProbeModel {
    var isShown = false
    @ObservationIgnored let probe = ProbeView()
}

private final class ProbeView: NSView {
    private(set) var arrivals = 0

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        if window != nil { arrivals += 1 }
    }
}

private struct Probe: NSViewRepresentable {
    let view: ProbeView

    func makeNSView(context _: Context) -> ProbeView { view }
    func updateNSView(_: ProbeView, context _: Context) {}
}

private struct ProbeHost: View {
    let model: ProbeModel

    var body: some View {
        ZStack {
            if model.isShown { Probe(view: model.probe).transition(.islandContent) }
        }
        .frame(width: 200, height: 100)
    }
}
