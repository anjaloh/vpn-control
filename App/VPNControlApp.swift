import AppKit
import SwiftUI
import VPNKit

@main
struct VPNControlApp: App {
    @NSApplicationDelegateAdaptor private var appDelegate: AppDelegate

    init() {
        AppModel.shared.start()
    }

    var body: some Scene {
        MenuBarExtra(isInserted: menuBarIconShown) {
            VPNMenu(model: .shared)
        } label: {
            let connected = AppModel.shared.anyConnected
            Image(systemName: connected ? "network.badge.shield.half.filled" : "network")
                .accessibilityLabel(connected ? "VPN connected" : "VPN not connected")
        }
        .menuBarExtraStyle(.menu)
    }

    private var menuBarIconShown: Binding<Bool> {
        Binding(
            get: { AppModel.shared.showsMenuBarIcon },
            set: { AppModel.shared.setShowsMenuBarIcon($0) }
        )
    }
}

private final class AppDelegate: NSObject, NSApplicationDelegate {
    /// macOS calls this when the person opens the app while it runs, for example
    /// from Spotlight or Finder. This is how the person gets a hidden icon back.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        AppModel.shared.setShowsMenuBarIcon(true)
        return false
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

        Button("Hide Menu Bar Icon…") {
            // Show the alert after the menu closes.
            DispatchQueue.main.async { confirmHideMenuBarIcon() }
        }

        Divider()

        Button("Quit VPN Control") { NSApplication.shared.terminate(nil) }
            .keyboardShortcut("q")
    }

    private func confirmHideMenuBarIcon() {
        let alert = NSAlert()
        alert.messageText = "Hide the menu bar icon?"
        alert.informativeText =
            "VPN Control continues to run, and the Control Center control continues to work. To show the icon again, open VPN Control again."
        alert.addButton(withTitle: "Hide Icon")
        alert.addButton(withTitle: "Cancel")
        NSApp.activate()
        if alert.runModal() == .alertFirstButtonReturn {
            model.setShowsMenuBarIcon(false)
        }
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
