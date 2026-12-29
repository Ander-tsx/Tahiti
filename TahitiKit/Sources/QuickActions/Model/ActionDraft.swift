import AppKit
import TahitiUI

/// Editable form of an action. Fields that don't apply to `kind` are ignored.
struct ActionDraft: Identifiable, Equatable {
    enum Problem: Equatable {
        case missingFile, invalidAddress, missingShortcut, missingScript, unknownSymbol
        case shortcutUsed(owner: String)
        case shortcutUnavailable
    }

    let id: UUID
    let kind: ActionKind
    let isNew: Bool
    var name = ""
    var symbolName: String?
    var tint = ActionTint.teal
    var shortcut: KeyCombo?
    var file: FileReference?
    var address = ""
    var shortcutName = ""
    var command = ShellCommand(script: "")
    var systemAction = SystemAction.takeScreenshot

    init(kind: ActionKind) {
        id = UUID()
        self.kind = kind
        isNew = true
    }

    init(action: QuickAction) {
        id = action.id
        kind = action.target.kind
        isNew = false
        name = action.customName ?? ""
        symbolName = action.customSymbolName
        tint = action.tint
        shortcut = action.shortcut
        switch action.target {
        case let .application(reference), let .file(reference): file = reference
        case let .website(url): address = url.absoluteString
        case let .shortcut(name): shortcutName = name
        case let .command(command): self.command = command
        case let .system(action): systemAction = action
        }
    }

    var target: ActionTarget? {
        switch kind {
        case .application, .file:
            file.map { kind == .application ? .application($0) : .file($0) }
        case .website:
            Self.url(from: address).map(ActionTarget.website)
        case .shortcut:
            shortcutName.isEmpty ? nil : .shortcut(name: shortcutName)
        case .command:
            command.script.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : .command(command)
        case .system:
            .system(systemAction)
        }
    }

    var action: QuickAction? {
        guard let target, problem == nil else { return nil }
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return QuickAction(
            id: id, target: target, customName: name.isEmpty ? nil : name, customSymbolName: symbolName, tint: tint,
            shortcut: shortcut
        )
    }

    /// The first thing to fix before saving, apart from shortcut conflicts, which the store checks.
    var problem: Problem? {
        if let symbolName, NSImage(systemSymbolName: symbolName, accessibilityDescription: nil) == nil {
            return .unknownSymbol
        }
        guard target == nil else { return nil }
        switch kind {
        case .application, .file: return .missingFile
        case .website: return .invalidAddress
        case .shortcut: return .missingShortcut
        case .command, .system: return .missingScript
        }
    }

    /// Accepts app links such as `mailto:` as well as addresses typed without `https://`.
    static func url(from text: String) -> URL? {
        let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty, !text.contains(where: \.isWhitespace) else { return nil }
        let hasScheme = text.contains("://") || text.wholeMatch(of: /(mailto|tel|facetime|sms):.+/) != nil
        guard let url = URL(string: hasScheme ? text : "https://\(text)"), let scheme = url.scheme?.lowercased(),
              scheme != "file"
        else { return nil }
        guard ["http", "https"].contains(scheme) else { return url }
        guard let host = url.host(), host == "localhost" || host.contains(".") || host.contains(":") else { return nil }
        return url
    }
}
