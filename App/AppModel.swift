import Foundation
import Observation
import ServiceManagement
import VPNKit
import WidgetKit

/// Owns the VPN state. It reads VPNs from macOS, does the connects and disconnects,
/// and publishes the state to the Control Center extension.
@MainActor
@Observable
final class AppModel {
    static let shared = AppModel()

    private(set) var services: [VPNService] = []
    private(set) var errors: [String: String] = [:]
    private(set) var opensAtLogin = SMAppService.mainApp.status == .enabled
    private(set) var showsMenuBarIcon =
        UserDefaults.standard.object(forKey: AppModel.showsMenuBarIconKey) as? Bool ?? true

    private static let showsMenuBarIconKey = "showsMenuBarIcon"

    @ObservationIgnored private let monitor = SystemVPNMonitor()
    @ObservationIgnored private let snapshots = SharedContainer.snapshots
    @ObservationIgnored private let inbox = SharedContainer.inbox
    @ObservationIgnored private var lastUsedID: String?

    var anyConnected: Bool { services.contains { $0.status == .connected } }

    private init() {
        lastUsedID = snapshots.read().lastUsedID
    }

    func start() {
        monitor.onChange = { [weak self] services in self?.publish(services) }
        monitor.start()
        observeCommands()
        processCommands()
        registerAtFirstLaunch()
    }

    /// Connects or disconnects a VPN because the person asked to.
    func setConnected(_ connect: Bool, id: String) {
        errors[id] = nil
        lastUsedID = id
        do {
            if connect {
                try monitor.connect(id)
            } else {
                try monitor.disconnect(id)
            }
        } catch {
            errors[id] = error.localizedDescription
        }
        publish(monitor.services)
    }

    func setOpensAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            // The status below shows the real result.
        }
        opensAtLogin = SMAppService.mainApp.status == .enabled
    }

    /// The app continues to run without the icon, so the control continues to work.
    /// To show the icon again, the person opens the app again.
    func setShowsMenuBarIcon(_ shown: Bool) {
        showsMenuBarIcon = shown
        UserDefaults.standard.set(shown, forKey: Self.showsMenuBarIconKey)
    }

    private func publish(_ services: [VPNService]) {
        if services != self.services { self.services = services }
        let ids = Set(services.map(\.id))
        errors = errors.filter { ids.contains($0.key) }

        // Compare with the file, not with `self.services`: the extension writes a
        // transition there, and the app must correct it if the request failed.
        let snapshot = VPNSnapshot(services: services, lastUsedID: lastUsedID)
        guard snapshots.read() != snapshot else { return }
        try? snapshots.write(snapshot)
        ControlCenter.shared.reloadControls(ofKind: SharedContainer.controlKind)
    }

    private func processCommands() {
        for command in inbox.drain(now: .now) {
            setConnected(command.connect, id: command.serviceID)
        }
    }

    private func observeCommands() {
        CFNotificationCenterAddObserver(
            CFNotificationCenterGetDarwinNotifyCenter(),
            nil,
            { _, _, _, _, _ in
                Task { @MainActor in AppModel.shared.processCommands() }
            },
            SharedContainer.commandNotification as CFString,
            nil,
            .deliverImmediately
        )
    }

    /// The control shows a live state only while the app runs, so the app opens
    /// at login by default. The person can turn this off in the menu.
    private func registerAtFirstLaunch() {
        let key = "didRegisterAtFirstLaunch"
        guard !UserDefaults.standard.bool(forKey: key) else { return }
        UserDefaults.standard.set(true, forKey: key)
        setOpensAtLogin(true)
    }
}
