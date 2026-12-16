import Testing
import VPNKit

// Raw values from SCNetworkConnectionStatus in <SystemConfiguration/SCNetworkConnection.h>:
// kSCNetworkConnectionInvalid = -1, Disconnected = 0, Connecting = 1,
// Connected = 2, Disconnecting = 3.
@Suite struct VPNStatusTests {
    @Test(arguments: [
        (Int32(-1), VPNStatus.unknown),
        (0, .disconnected),
        (1, .connecting),
        (2, .connected),
        (3, .disconnecting),
        (42, .unknown),
    ])
    func mapsSystemConfigurationValues(raw: Int32, expected: VPNStatus) {
        #expect(VPNStatus(systemConfigurationValue: raw) == expected)
    }

    @Test func connectedAndConnectingShowAsOn() {
        #expect(VPNStatus.connected.isOn)
        #expect(VPNStatus.connecting.isOn)
        #expect(!VPNStatus.disconnected.isOn)
        #expect(!VPNStatus.disconnecting.isOn)
        #expect(!VPNStatus.unknown.isOn)
    }

    @Test func onlyTransitionsAreTransitioning() {
        #expect(VPNStatus.connecting.isTransitioning)
        #expect(VPNStatus.disconnecting.isTransitioning)
        #expect(!VPNStatus.connected.isTransitioning)
        #expect(!VPNStatus.disconnected.isTransitioning)
    }

    @Test(arguments: [
        (VPNStatus.disconnected, "Not Connected"),
        (.connecting, "Connecting…"),
        (.connected, "Connected"),
        (.disconnecting, "Disconnecting…"),
        (.unknown, "Unknown"),
    ])
    func labelsAreTheTextsThatThePersonReads(status: VPNStatus, expected: String) {
        #expect(status.label == expected)
    }

    // The medium tile in Control Center has space for approximately 11 characters on one line.
    @Test(arguments: [
        (VPNStatus.disconnected, "Off"),
        (.connecting, "Connecting…"),
        (.connected, "Connected"),
        (.disconnecting, "Stopping…"),
        (.unknown, "Unknown"),
    ])
    func controlLabelsAreShort(status: VPNStatus, expected: String) {
        #expect(status.controlLabel == expected)
        #expect(status.controlLabel.count <= 11)
    }
}
