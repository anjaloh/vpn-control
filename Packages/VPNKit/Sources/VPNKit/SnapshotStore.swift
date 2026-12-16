import Foundation

/// The VPN state that the app shares with the Control Center extension.
public struct VPNSnapshot: Codable, Equatable, Sendable {
    public var services: [VPNService]
    public var lastUsedID: String?

    public init(services: [VPNService], lastUsedID: String?) {
        self.services = services
        self.lastUsedID = lastUsedID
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

    /// Shows a connect or disconnect as started before the app confirms it,
    /// so the toggle does not jump back while the app works.
    public func markTransition(serviceID: String, connect: Bool) throws {
        var snapshot = read()
        guard let index = snapshot.services.firstIndex(where: { $0.id == serviceID }) else { return }
        snapshot.services[index].status = connect ? .connecting : .disconnecting
        try write(snapshot)
    }
}
