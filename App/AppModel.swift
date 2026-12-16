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

    /// The VPNs with the status to show: an open request shows as a transition.
    private(set) var services: [VPNService] = []
    private var phases = ConnectionPhases()
    private(set) var opensAtLogin = SMAppService.mainApp.status == .enabled
    private(set) var showsMenuBarIcon =
        UserDefaults.standard.object(forKey: AppModel.showsMenuBarIconKey) as? Bool ?? true

    private static let showsMenuBarIconKey = "showsMenuBarIcon"

    @ObservationIgnored private let monitor = SystemVPNMonitor()
    @ObservationIgnored private let snapshots = SharedContainer.snapshots
    @ObservationIgnored private let inbox = SharedContainer.inbox
    @ObservationIgnored private var lastUsedID: String?

    var errors: [String: String] { phases.errors }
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
    func setConnected(_ connect: Bool, id: String, at time: Date = .now) {
        lastUsedID = id
        phases.apply(.request(ConnectionRequest(connect: connect, since: time)), to: id)
        do {
            if connect {
                try monitor.connect(id)
            } else {
                try monitor.disconnect(id)
            }
        } catch {
            phases.apply(.failure(error.localizedDescription), to: id)
        }
        publish(monitor.services)

        // macOS sends no event when a request has no effect. End such a request by time.
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(ConnectionPhase.timeout + 1))
            guard let self else { return }
            publish(monitor.services)
        }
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

    /// Takes the VPNs with the status that macOS reports.
    private func publish(_ system: [VPNService]) {
        phases.update(services: system, now: .now)
        let shown = phases.shown(system)
        if shown != services { services = shown }

        // Compare with the file, not with `self.services`: the extension writes a
        // request there, and the app must remove it when the request ends.
        let snapshot = VPNSnapshot(services: system, requests: phases.requests, lastUsedID: lastUsedID)
        guard snapshots.read() != snapshot else { return }
        try? snapshots.write(snapshot)
        ControlCenter.shared.reloadControls(ofKind: SharedContainer.controlKind)
    }

    private func processCommands() {
        for command in inbox.drain(now: .now) {
            // The same time as in the request that the extension wrote to the snapshot.
            setConnected(command.connect, id: command.serviceID, at: command.issued)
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
