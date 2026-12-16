import AppIntents
import SwiftUI
import VPNKit
import WidgetKit

@main
struct VPNControlWidgets: WidgetBundle {
    var body: some Widget {
        VPNControlWidget()
    }
}

/// The Control Center toggle. Add it more than one time to get one toggle for each VPN.
struct VPNControlWidget: ControlWidget {
    var body: some ControlWidgetConfiguration {
        AppIntentControlConfiguration(kind: SharedContainer.controlKind, provider: Provider()) { state in
            ControlWidgetToggle(isOn: state.isOn, action: ToggleVPNIntent(serviceID: state.serviceID)) {
                Label(state.name, systemImage: "network.badge.shield.half.filled")
            } valueLabel: { _ in
                Text(state.detail)
            }
            .disabled(state.serviceID.isEmpty)
        }
        .displayName("VPN")
        .description("Connect or disconnect a VPN on this Mac.")
    }
}

extension VPNControlWidget {
    struct State {
        var serviceID: String
        var name: String
        var detail: String
        var isOn: Bool
    }

    struct Provider: AppIntentControlValueProvider {
        func previewValue(configuration: SelectVPNIntent) -> State {
            State(serviceID: "", name: configuration.vpn?.name ?? "VPN", detail: "Off", isOn: false)
        }

        func currentValue(configuration: SelectVPNIntent) async throws -> State {
            let snapshot = SharedContainer.snapshots.read()
            let target = ControlTarget.resolve(
                services: snapshot.services,
                selectedID: configuration.vpn?.id,
                lastUsedID: snapshot.lastUsedID
            )
            switch target {
            case let .service(service):
                // "Not Connected" does not fit on one line of the medium tile.
                let detail = service.status == .disconnected ? "Off" : service.status.label
                return State(serviceID: service.id, name: service.name, detail: detail, isOn: service.status.isOn)
            case .unavailable:
                return State(
                    serviceID: "", name: configuration.vpn?.name ?? "VPN", detail: "Not Available", isOn: false)
            case .noneConfigured:
                return State(serviceID: "", name: "VPN", detail: "No VPNs", isOn: false)
            }
        }
    }
}
