import AppIntents
import AppKit
import VPNKit
import WidgetKit

/// A VPN in the control's configuration picker. The list is the last state that the app shared.
struct VPNEntity: AppEntity {
    static let typeDisplayRepresentation: TypeDisplayRepresentation = "VPN"
    static let defaultQuery = VPNEntityQuery()

    let id: String
    let name: String

    var displayRepresentation: DisplayRepresentation { DisplayRepresentation(title: "\(name)") }
}

struct VPNEntityQuery: EntityQuery {
    func entities(for identifiers: [String]) async throws -> [VPNEntity] {
        allEntities.filter { identifiers.contains($0.id) }
    }

    func suggestedEntities() async throws -> [VPNEntity] {
        allEntities
    }

    private var allEntities: [VPNEntity] {
        SharedContainer.snapshots.read().services.map { VPNEntity(id: $0.id, name: $0.name) }
    }
}

/// Selects the VPN that one toggle controls.
struct SelectVPNIntent: ControlConfigurationIntent {
    static let title: LocalizedStringResource = "Select VPN"
    static let isDiscoverable = false

    @Parameter(title: "VPN", description: "Leave empty to use the VPN that you used last.")
    var vpn: VPNEntity?

    func perform() async throws -> some IntentResult { .result() }
}

/// Runs in the sandboxed extension, which cannot control VPNs.
/// Thus it gives the command to the app and wakes the app.
struct ToggleVPNIntent: SetValueIntent {
    static let title: LocalizedStringResource = "Connect or Disconnect VPN"
    static let isDiscoverable = false

    @Parameter(title: "VPN ID")
    var serviceID: String

    @Parameter(title: "Connected")
    var value: Bool

    init() {}

    init(serviceID: String) {
        self.serviceID = serviceID
    }

    func perform() async throws -> some IntentResult {
        guard !serviceID.isEmpty else { return .result() }

        let now = Date.now
        try SharedContainer.inbox.post(VPNCommand(serviceID: serviceID, connect: value, issued: now))
        try? SharedContainer.snapshots.addRequest(
            ConnectionRequest(connect: value, since: now), serviceID: serviceID)

        if appIsRunning {
            CFNotificationCenterPostNotification(
                CFNotificationCenterGetDarwinNotifyCenter(),
                CFNotificationName(SharedContainer.commandNotification as CFString),
                nil, nil, true
            )
        } else {
            // The app reads the inbox when it starts.
            await openApp()
        }
        return .result()
    }

    private var appIsRunning: Bool {
        !NSRunningApplication.runningApplications(withBundleIdentifier: appBundleID).isEmpty
    }

    /// The extension is at VPN Control.app/Contents/PlugIns/<name>.appex.
    private var appURL: URL {
        Bundle.main.bundleURL.deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    }

    private var appBundleID: String {
        Bundle(url: appURL)?.bundleIdentifier ?? ""
    }

    private func openApp() async {
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = false
        _ = try? await NSWorkspace.shared.openApplication(at: appURL, configuration: configuration)
    }
}
