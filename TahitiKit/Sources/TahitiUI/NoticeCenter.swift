import Foundation
import Observation
import SwiftUI

/// A transient message shown by the closed island.
public struct Notice: Identifiable, Equatable, Sendable {
    public let id: UUID
    public let symbolName: String
    public let title: String
    public let detail: String?
    /// Progress from 0 to 1, drawn as a level bar.
    public let level: Double?
    public let tint: Color
    public let duration: TimeInterval
    /// A notice replaces the visible or queued one that has the same key.
    public let replacementKey: String?

    public init(
        symbolName: String,
        title: String,
        detail: String? = nil,
        level: Double? = nil,
        tint: Color = .white,
        duration: TimeInterval = 2.5,
        replacementKey: String? = nil
    ) {
        id = UUID()
        self.symbolName = symbolName
        self.title = title
        self.detail = detail
        self.level = level
        self.tint = tint
        self.duration = duration
        self.replacementKey = replacementKey
    }
}

@MainActor
@Observable
public final class NoticeCenter {
    public private(set) var current: Notice?
    @ObservationIgnored private var queue: [Notice] = []
    @ObservationIgnored private var expiry: Task<Void, Never>?

    public init() {}

    public func post(_ notice: Notice) {
        if let key = notice.replacementKey {
            queue.removeAll { $0.replacementKey == key }
            if current?.replacementKey == key { return show(notice) }
        }
        if current == nil {
            show(notice)
        } else {
            queue.append(notice)
        }
    }

    public func dismiss() {
        expiry?.cancel()
        if queue.isEmpty {
            current = nil
        } else {
            show(queue.removeFirst())
        }
    }

    private func show(_ notice: Notice) {
        expiry?.cancel()
        current = notice
        expiry = Task { [weak self] in
            try? await Task.sleep(for: .seconds(notice.duration))
            guard !Task.isCancelled else { return }
            self?.dismiss()
        }
    }
}
