import AppKit
import SwiftUI
import VPNKit

@main
struct VPNControlApp: App {
    init() {
        AppModel.shared.start()
    }

    var body: some Scene {
        MenuBarExtra {
            VPNMenu(model: .shared)
        } label: {
            let connected = AppModel.shared.anyConnected
            Image(systemName: connected ? "network.badge.shield.half.filled" : "network")
                .accessibilityLabel(connected ? "VPN connected" : "VPN not connected")
        }
        .menuBarExtraStyle(.menu)
    }
}

private struct VPNMenu: View {
    let model: AppModel

    var body: some View {
        if model.services.isEmpty {
            Text("No VPNs Configured")
        }

        ForEach(model.services) { service in
            Toggle(title(for: service), isOn: binding(for: service))
                .disabled(!service.isEnabled || service.status.isTransitioning)
            if let error = model.errors[service.id] {
                Text(error)
            }
        }

        Divider()

        Button("VPN Settings…") {
            if let url = URL(
                string: "x-apple.systempreferences:com.apple.NetworkExtensionSettingsUI.NESettingsUIExtension")
            {
                NSWorkspace.shared.open(url)
            }
        }

        Toggle("Open at Login", isOn: Binding(get: { model.opensAtLogin }, set: { model.setOpensAtLogin($0) }))

        Divider()

        Button("Quit VPN Control") { NSApplication.shared.terminate(nil) }
            .keyboardShortcut("q")
    }

    private func title(for service: VPNService) -> String {
        service.status.isTransitioning ? "\(service.name) (\(service.status.label))" : service.name
    }

    private func binding(for service: VPNService) -> Binding<Bool> {
        Binding(
            get: { service.status.isOn },
            set: { model.setConnected($0, id: service.id) }
        )
    }
}
