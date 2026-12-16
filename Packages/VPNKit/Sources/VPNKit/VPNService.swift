import Foundation

/// The connection state of a VPN service, as macOS reports it.
public enum VPNStatus: String, Codable, Sendable, CaseIterable {
    case disconnected, connecting, connected, disconnecting, unknown

    /// Maps a raw `SCNetworkConnectionStatus` value.
    public init(systemConfigurationValue raw: Int32) {
        switch raw {
        case 0: self = .disconnected
        case 1: self = .connecting
        case 2: self = .connected
        case 3: self = .disconnecting
        default: self = .unknown
        }
    }

    /// True when a toggle for this VPN must show "on".
    public var isOn: Bool { self == .connected || self == .connecting }

    public var isTransitioning: Bool { self == .connecting || self == .disconnecting }

    public var label: String {
        switch self {
        case .disconnected: "Not Connected"
        case .connecting: "Connecting…"
        case .connected: "Connected"
        case .disconnecting: "Disconnecting…"
        case .unknown: "Unknown"
        }
    }

    /// The text for the Control Center tile, where a long text breaks into two lines.
    public var controlLabel: String {
        switch self {
        case .disconnected: "Off"
        case .connecting: "Starting…"
        case .disconnecting: "Stopping…"
        case .connected, .unknown: label
        }
    }
}

/// A VPN service from the current macOS network set.
public struct VPNService: Codable, Hashable, Identifiable, Sendable {
    /// The service ID that macOS gives. It does not change when the service gets a new name.
    public let id: String
    public var name: String
    public var status: VPNStatus
    public var isEnabled: Bool

    public init(id: String, name: String, status: VPNStatus, isEnabled: Bool) {
        self.id = id
        self.name = name
        self.status = status
        self.isEnabled = isEnabled
    }
}

/// Decides which network services are VPNs.
public enum ServiceKind {
    /// PPP subtypes that tunnel over another network. Modem, PPPoE and Bluetooth are dial-up links.
    private static let vpnPPPSubtypes: Set<String> = ["L2TP", "PPTP"]

    public static func isVPN(interfaceType: String, subtype: String?) -> Bool {
        switch interfaceType {
        case "VPN", "IPSec": true
        case "PPP": subtype.map(vpnPPPSubtypes.contains) ?? false
        default: false
        }
    }
}
