import Observation
import ServiceManagement

enum LoginItemStatus {
    case enabled, disabled, requiresApproval
}

@MainActor
protocol LoginItemService {
    var status: LoginItemStatus { get }
    func register() throws
    func unregister() throws
    func openSystemSettings()
}

struct SystemLoginItemService: LoginItemService {
    var status: LoginItemStatus {
        switch SMAppService.mainApp.status {
        case .enabled: .enabled
        case .requiresApproval: .requiresApproval
        default: .disabled
        }
    }

    func register() throws { try SMAppService.mainApp.register() }
    func unregister() throws { try SMAppService.mainApp.unregister() }
    func openSystemSettings() { SMAppService.openSystemSettingsLoginItems() }
}

@MainActor
@Observable
final class LoginItem {
    private(set) var status: LoginItemStatus
    private(set) var errorMessage: String?
    @ObservationIgnored private let service: any LoginItemService

    init(service: any LoginItemService) {
        self.service = service
        status = service.status
    }

    /// A pending item counts as on, because the user already asked for it.
    var isOn: Bool { status != .disabled }

    func setOn(_ isOn: Bool) {
        errorMessage = nil
        do {
            if isOn {
                try service.register()
            } else {
                try service.unregister()
            }
        } catch {
            errorMessage = error.localizedDescription
        }
        refresh()
        // Registering an item the user turned off in System Settings throws, but only needs approval.
        if status == .requiresApproval { errorMessage = nil }
    }

    func refresh() {
        status = service.status
    }

    func openSystemSettings() {
        service.openSystemSettings()
    }
}
