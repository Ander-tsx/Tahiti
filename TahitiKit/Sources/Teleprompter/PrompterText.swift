import AppKit
import SwiftUI

/// Scrolling text in AppKit, which draws only the visible part of long scripts and moves with the display.
struct PrompterText: NSViewRepresentable {
    let text: String
    let fontSize: Double
    /// How long the whole text takes at the chosen speed.
    let duration: TimeInterval
    let isRunning: Bool
    let restartCount: Int
    let onMove: (Double) -> Void

    func makeNSView(context _: Context) -> PrompterScrollView { PrompterScrollView() }

    func updateNSView(_ view: PrompterScrollView, context _: Context) {
        view.onMove = onMove
        view.show(text, fontSize: fontSize)
        view.duration = duration
        view.restart(count: restartCount)
        view.isRunning = isRunning
    }

    static func dismantleNSView(_ view: PrompterScrollView, coordinator _: ()) {
        view.isRunning = false
    }
}

final class PrompterScrollView: NSScrollView {
    /// Where the line being read sits, from the top.
    private static let readingLine = 0.36

    var onMove: (Double) -> Void = { _ in }
    var duration: TimeInterval = 0
    var isRunning = false {
        didSet { if isRunning != oldValue { runningChanged() } }
    }

    private let textView = NSTextView(usingTextLayoutManager: false)
    private var link: CADisplayLink?
    private var lastTick: CFTimeInterval?
    /// Finer than the pixels the view scrolls by, so slow speeds stay even.
    private var offset: CGFloat = 0
    private var restartCount: Int?
    private var shown: (text: String, fontSize: Double)?
    private var reported = -1.0

    init() {
        super.init(frame: .zero)
        drawsBackground = false
        hasVerticalScroller = false
        verticalScrollElasticity = .none
        horizontalScrollElasticity = .none
        automaticallyAdjustsContentInsets = false
        textView.isEditable = false
        textView.isSelectable = false
        textView.drawsBackground = false
        textView.isVerticallyResizable = true
        textView.autoresizingMask = .width
        textView.textContainerInset = NSSize(width: 0, height: 0)
        textView.textContainer?.lineFragmentPadding = 0
        textView.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude)
        documentView = textView
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) { fatalError("init(coder:) is not supported") }

    var travel: CGFloat { max(textHeight, 1) }

    private var textHeight: CGFloat {
        guard let container = textView.textContainer, let manager = textView.layoutManager else { return 0 }
        manager.ensureLayout(for: container)
        return manager.usedRect(for: container).height
    }

    func show(_ text: String, fontSize: Double) {
        guard shown?.text != text || shown?.fontSize != fontSize else { return }
        let progress = shown == nil ? 0 : offset / travel
        shown = (text, fontSize)
        let paragraph = NSMutableParagraphStyle()
        paragraph.lineSpacing = fontSize * 0.18
        paragraph.paragraphSpacing = fontSize * 0.35
        textView.textStorage?.setAttributedString(NSAttributedString(string: text, attributes: [
            .font: NSFont.systemFont(ofSize: fontSize, weight: .semibold),
            .foregroundColor: NSColor.white,
            .paragraphStyle: paragraph,
        ]))
        scroll(to: progress * travel)
    }

    func restart(count: Int) {
        guard count != restartCount else { return }
        restartCount = count
        scroll(to: 0)
    }

    /// Room above and below lets the first and the last line reach the reading line.
    override func layout() {
        super.layout()
        let height = contentView.bounds.height
        let insets = NSEdgeInsets(
            top: height * Self.readingLine, left: 0, bottom: height * (1 - Self.readingLine), right: 0
        )
        guard insets.top != contentInsets.top else { return }
        contentInsets = insets
        scroll(to: offset)
    }

    override func scrollWheel(with event: NSEvent) {
        super.scrollWheel(with: event)
        offset = min(max(contentView.bounds.minY + contentInsets.top, 0), travel)
        report()
    }

    func advance(by seconds: TimeInterval) {
        guard duration > 0 else { return }
        scroll(to: offset + travel * seconds / duration)
        report()
    }

    private func scroll(to target: CGFloat) {
        offset = min(max(target, 0), travel)
        contentView.scroll(to: NSPoint(x: 0, y: offset - contentInsets.top))
        reflectScrolledClipView(contentView)
    }

    private func report() {
        let progress = offset / travel
        guard abs(progress - reported) >= 0.002 || progress >= 1 || progress == 0, progress != reported else { return }
        reported = progress
        onMove(progress)
    }

    private func runningChanged() {
        link?.invalidate()
        link = nil
        lastTick = nil
        guard isRunning else { return }
        link = displayLink(target: self, selector: #selector(tick))
        link?.add(to: .main, forMode: .common)
    }

    @objc private func tick(_ link: CADisplayLink) {
        defer { lastTick = link.timestamp }
        guard let lastTick else { return }
        advance(by: min(link.timestamp - lastTick, 0.1))
    }
}
