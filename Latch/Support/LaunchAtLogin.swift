import Foundation
import ServiceManagement

struct LaunchAtLogin {
    private let service: SMAppService

    init(service: SMAppService = .mainApp) {
        self.service = service
    }

    var isEnabled: Bool {
        get throws {
            switch service.status {
            case .enabled, .requiresApproval:
                true
            case .notRegistered, .notFound:
                false
            @unknown default:
                throw LaunchAtLoginError.unknownStatus
            }
        }
    }

    func setEnabled(_ enabled: Bool) throws {
        switch service.status {
        case .requiresApproval where enabled:
            throw LaunchAtLoginError.requiresApproval
        case .requiresApproval where !enabled:
            try service.unregister()
        case .enabled where enabled, .notRegistered where !enabled, .notFound where !enabled:
            return
        default:
            if enabled {
                try service.register()
            } else {
                try service.unregister()
            }
        }
    }
}

enum LaunchAtLoginError: LocalizedError {
    case requiresApproval
    case unknownStatus

    var errorDescription: String? {
        switch self {
        case .requiresApproval:
            "Approve Latch in Login Items"
        case .unknownStatus:
            "Latch couldn’t determine its login status"
        }
    }

    var recoverySuggestion: String? {
        switch self {
        case .requiresApproval:
            "Open System Settings > General > Login Items & Extensions, allow Latch, then try again."
        case .unknownStatus:
            "Check System Settings > General > Login Items & Extensions, then try again."
        }
    }
}
