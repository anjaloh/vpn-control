import Foundation
import Testing
import VPNKit

@Suite struct SnapshotStoreTests {
    let store = SnapshotStore(
        file: FileManager.default.temporaryDirectory
            .appending(path: "SnapshotStoreTests-\(UUID().uuidString)/snapshot.json")
    )

    @Test func readWithoutAFileIsEmpty() {
        #expect(store.read() == VPNSnapshot(services: [], lastUsedID: nil))
    }

    @Test func writeThenReadRoundTrips() throws {
        let snapshot = VPNSnapshot(
            services: [VPNService(id: "A", name: "Office", status: .connected, isEnabled: true)],
            lastUsedID: "A"
        )
        try store.write(snapshot)
        #expect(store.read() == snapshot)
    }

    @Test func markTransitionChangesOnlyThatService() throws {
        try store.write(
            VPNSnapshot(
                services: [
                    VPNService(id: "A", name: "Office", status: .disconnected, isEnabled: true),
                    VPNService(id: "B", name: "Home", status: .connected, isEnabled: true),
                ],
                lastUsedID: nil
            ))

        try store.markTransition(serviceID: "A", connect: true)

        let services = store.read().services
        #expect(services.map(\.status) == [.connecting, .connected])
    }

    @Test func markTransitionForADisconnectShowsDisconnecting() throws {
        try store.write(
            VPNSnapshot(
                services: [VPNService(id: "A", name: "Office", status: .connected, isEnabled: true)],
                lastUsedID: nil
            ))

        try store.markTransition(serviceID: "A", connect: false)

        #expect(store.read().services.map(\.status) == [.disconnecting])
    }
}
