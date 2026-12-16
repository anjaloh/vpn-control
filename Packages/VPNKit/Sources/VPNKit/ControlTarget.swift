/// The VPN that one Control Center toggle controls.
public enum ControlTarget: Equatable, Sendable {
    case service(VPNService)
    /// The person selected a VPN that macOS no longer has.
    case unavailable
    case noneConfigured

    /// Finds the target for a toggle.
    ///
    /// A selected VPN never falls back to another VPN, because the person chose it.
    /// Without a selection, the order is: the last used VPN, a connected VPN,
    /// the first enabled VPN, the first VPN.
    public static func resolve(services: [VPNService], selectedID: String?, lastUsedID: String?) -> ControlTarget {
        if let selectedID {
            return services.first { $0.id == selectedID }.map(ControlTarget.service) ?? .unavailable
        }
        let service =
            services.first { $0.id == lastUsedID }
            ?? services.first { $0.status.isOn }
            ?? services.first { $0.isEnabled }
            ?? services.first
        return service.map(ControlTarget.service) ?? .noneConfigured
    }
}
