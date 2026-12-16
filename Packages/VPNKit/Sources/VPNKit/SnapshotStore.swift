import Foundation

/// The VPN state that the app shares with the Control Center extension.
public struct VPNSnapshot: Codable, Equatable, Sendable {
    /// The services with the status that macOS reports.
    public var services: [VPNService]
    /// The requests that macOS did not start yet, by service ID.
    public var requests: [String: ConnectionRequest]
    public var lastUsedID: String?

    public init(services: [VPNService], requests: [String: ConnectionRequest] = [:], lastUsedID: String?) {
        self.services = services
        self.requests = requests
        self.lastUsedID = lastUsedID
    }

    /// The services with the status to show to the person at this time.
    public func shownServices(now: Date) -> [VPNService] {
        var phases = ConnectionPhases(requests: requests)
        phases.update(services: services, now: now)
        return phases.shown(services)
    }

    public static let empty = VPNSnapshot(services: [], lastUsedID: nil)
}

/// Reads and writes the shared snapshot as one JSON file. Writes are atomic,
/// so a reader never sees a half-written file.
public struct SnapshotStore: Sendable {
    public let file: URL

    public init(file: URL) {
        self.file = file
    }

    public func read() -> VPNSnapshot {
        guard let data = try? Data(contentsOf: file),
            let snapshot = try? JSONDecoder().decode(VPNSnapshot.self, from: data)
        else { return .empty }
        return snapshot
    }

    public func write(_ snapshot: VPNSnapshot) throws {
        try FileManager.default.createDirectory(
            at: file.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        try JSONEncoder().encode(snapshot).write(to: file, options: .atomic)
    }

    /// Records a request before the app confirms it, so the toggle does not
    /// jump back while the app works.
    public func addRequest(_ request: ConnectionRequest, serviceID: String) throws {
        var snapshot = read()
        guard snapshot.services.contains(where: { $0.id == serviceID }) else { return }
        snapshot.requests[serviceID] = request
        try write(snapshot)
    }
}
