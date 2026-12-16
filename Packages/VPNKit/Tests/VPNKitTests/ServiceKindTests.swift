import Testing
import VPNKit

// Interface type strings from <SystemConfiguration/SCNetworkConfiguration.h>
// (kSCNetworkInterfaceType*). The rows below come from `SCNetworkSetCopyServices`
// on a real Mac: "Tailscale" is VPN/io.tailscale.ipn.macsys and
// "LG Monitor Controls" is PPP/Modem.
@Suite struct ServiceKindTests {
    @Test(
        arguments: [
            ("VPN", "io.tailscale.ipn.macsys"),
            ("VPN", nil),
            ("IPSec", nil),
            ("PPP", "L2TP"),
            ("PPP", "PPTP"),
        ] as [(String, String?)])
    func vpnInterfacesAreVPNs(type: String, subtype: String?) {
        #expect(ServiceKind.isVPN(interfaceType: type, subtype: subtype))
    }

    @Test(
        arguments: [
            ("PPP", "Modem"),
            ("PPP", "PPPoE"),
            ("PPP", "Bluetooth"),
            ("PPP", nil),
            ("Ethernet", nil),
            ("IEEE80211", nil),
            ("Bridge", nil),
        ] as [(String, String?)])
    func otherInterfacesAreNotVPNs(type: String, subtype: String?) {
        #expect(!ServiceKind.isVPN(interfaceType: type, subtype: subtype))
    }
}
