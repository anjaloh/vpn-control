import Foundation
import SystemConfiguration

/// Reads, watches and controls the VPN services of the current macOS network set
/// through the SystemConfiguration framework.
///
/// It does not poll. macOS calls back when the network configuration changes
/// (a VPN is added, removed or renamed) and when the status of a VPN changes.
/// This class must run outside the App Sandbox.
@MainActor
public final class SystemVPNMonitor {
    public enum Failure: LocalizedError {
        case unknownService
        case systemConfiguration(code: Int32)

        public var errorDescription: String? {
            switch self {
            case .unknownService: "macOS does not have this VPN anymore."
            case let .systemConfiguration(code): String(cString: SCErrorString(code))
            }
        }
    }

    /// Called on the main actor with the full list each time something changes.
    public var onChange: (([VPNService]) -> Void)?

    public private(set) var services: [VPNService] = []

    private let preferences: SCPreferences
    private var connections: [String: SCNetworkConnection] = [:]

    public init() {
        guard let preferences = SCPreferencesCreate(nil, "VPNControl" as CFString, nil) else {
            fatalError("SCPreferencesCreate failed: \(String(cString: SCErrorString(SCError())))")
        }
        self.preferences = preferences
    }

    /// Starts to watch for changes and reads the first list.
    public func start() {
        var context = SCPreferencesContext(
            version: 0, info: Unmanaged.passUnretained(self).toOpaque(),
            retain: nil, release: nil, copyDescription: nil
        )
        SCPreferencesSetCallback(
            preferences,
            { _, _, info in
                guard let info else { return }
                let monitor = Unmanaged<SystemVPNMonitor>.fromOpaque(info).takeUnretainedValue()
                MainActor.assumeIsolated { monitor.reload() }
            }, &context)
        SCPreferencesSetDispatchQueue(preferences, .main)
        reload()
    }

    public func connect(_ id: String) throws {
        guard let connection = connections[id] else { throw Failure.unknownService }
        // linger = true: the VPN stays connected when this app quits.
        guard SCNetworkConnectionStart(connection, nil, true) else {
            throw Failure.systemConfiguration(code: SCError())
        }
    }

    public func disconnect(_ id: String) throws {
        guard let connection = connections[id] else { throw Failure.unknownService }
        guard SCNetworkConnectionStop(connection, true) else {
            throw Failure.systemConfiguration(code: SCError())
        }
    }

    /// Reads the VPN list again and keeps one status watcher for each VPN.
    public func reload() {
        SCPreferencesSynchronize(preferences)
        let found = Self.readServices(from: preferences)

        let ids = Set(found.map(\.id))
        for (id, connection) in connections where !ids.contains(id) {
            SCNetworkConnectionSetDispatchQueue(connection, nil)
            connections[id] = nil
        }
        for service in found where connections[service.id] == nil {
            connections[service.id] = makeConnection(for: service.id)
        }

        services = found.map { service in
            var service = service
            if let connection = connections[service.id] {
                service.status = VPNStatus(systemConfigurationValue: SCNetworkConnectionGetStatus(connection).rawValue)
            }
            return service
        }
        onChange?(services)
    }

    private func statusChanged(id: String, raw: Int32) {
        guard let index = services.firstIndex(where: { $0.id == id }) else { return }
        let status = VPNStatus(systemConfigurationValue: raw)
        guard services[index].status != status else { return }
        services[index].status = status
        onChange?(services)
    }

    private func makeConnection(for id: String) -> SCNetworkConnection? {
        let box = Unmanaged.passRetained(CallbackBox(monitor: self, id: id))
        var context = SCNetworkConnectionContext(
            version: 0, info: box.toOpaque(),
            retain: nil,
            release: { info in Unmanaged<CallbackBox>.fromOpaque(info).release() },
            copyDescription: nil
        )
        guard
            let connection = SCNetworkConnectionCreateWithServiceID(
                nil, id as CFString,
                { _, status, info in
                    guard let info else { return }
                    let box = Unmanaged<CallbackBox>.fromOpaque(info).takeUnretainedValue()
                    let raw = status.rawValue
                    MainActor.assumeIsolated { box.monitor?.statusChanged(id: box.id, raw: raw) }
                }, &context)
        else {
            box.release()
            return nil
        }
        // Read the status one time before the dispatch queue is set. If the first read
        // comes after it, macOS returns "disconnected" until the next status change.
        _ = SCNetworkConnectionGetStatus(connection)
        SCNetworkConnectionSetDispatchQueue(connection, .main)
        return connection
    }

    private static func readServices(from preferences: SCPreferences) -> [VPNService] {
        guard let set = SCNetworkSetCopyCurrent(preferences),
            let all = SCNetworkSetCopyServices(set) as? [SCNetworkService]
        else { return [] }

        return all.compactMap { service -> VPNService? in
            guard let interface = SCNetworkServiceGetInterface(service),
                let type = SCNetworkInterfaceGetInterfaceType(interface) as String?,
                let id = SCNetworkServiceGetServiceID(service) as String?
            else { return nil }
            let subtype = SCNetworkInterfaceGetInterface(interface)
                .flatMap { SCNetworkInterfaceGetInterfaceType($0) as String? }
            guard ServiceKind.isVPN(interfaceType: type, subtype: subtype) else { return nil }
            return VPNService(
                id: id,
                name: (SCNetworkServiceGetName(service) as String?) ?? "VPN",
                status: .unknown,
                isEnabled: SCNetworkServiceGetEnabled(service)
            )
        }
        .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
}

/// Carries the monitor and the service ID into a C status callback.
private final class CallbackBox: @unchecked Sendable {
    weak var monitor: SystemVPNMonitor?
    let id: String

    @MainActor init(monitor: SystemVPNMonitor, id: String) {
        self.monitor = monitor
        self.id = id
    }
}
