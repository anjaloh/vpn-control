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

    @Test func addRequestRecordsTheRequestAndKeepsTheStatus() throws {
        let services = [
            VPNService(id: "A", name: "Office", status: .disconnected, isEnabled: true),
            VPNService(id: "B", name: "Home", status: .connected, isEnabled: true),
        ]
        try store.write(VPNSnapshot(services: services, lastUsedID: nil))
        let request = ConnectionRequest(connect: true, since: Date(timeIntervalSince1970: 1_000))

        try store.addRequest(request, serviceID: "A")

        #expect(store.read() == VPNSnapshot(services: services, requests: ["A": request], lastUsedID: nil))
    }

    @Test func addRequestForAnUnknownServiceChangesNothing() throws {
        let snapshot = VPNSnapshot(
            services: [VPNService(id: "A", name: "Office", status: .connected, isEnabled: true)],
            lastUsedID: nil
        )
        try store.write(snapshot)

        try store.addRequest(
            ConnectionRequest(connect: false, since: Date(timeIntervalSince1970: 1_000)), serviceID: "gone")

        #expect(store.read() == snapshot)
    }

    // The app does not run, so only the reader can end an old request.
    @Test func shownServicesShowARequestOnlyFor30Seconds() {
        let since = Date(timeIntervalSince1970: 1_000)
        let office = VPNService(id: "A", name: "Office", status: .connected, isEnabled: true)
        let snapshot = VPNSnapshot(
            services: [office],
            requests: ["A": ConnectionRequest(connect: false, since: since)],
            lastUsedID: nil
        )

        #expect(snapshot.shownServices(now: since.addingTimeInterval(30)).map(\.status) == [.disconnecting])
        #expect(snapshot.shownServices(now: since.addingTimeInterval(31)) == [office])
    }
}
