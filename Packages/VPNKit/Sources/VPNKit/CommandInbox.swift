import Foundation

/// A request from the Control Center extension to connect or disconnect a VPN.
public struct VPNCommand: Codable, Hashable, Sendable {
    public let serviceID: String
    public let connect: Bool
    public let issued: Date

    public init(serviceID: String, connect: Bool, issued: Date) {
        self.serviceID = serviceID
        self.connect = connect
        self.issued = issued
    }
}

/// A folder of command files that the sandboxed extension writes and the app reads.
///
/// Each command is a separate file with a unique name, so two writers never
/// overwrite each other. The app removes each file after it reads it.
public struct CommandInbox: Sendable {
    /// Commands older than this are dropped, so a late app start cannot flip a VPN unexpectedly.
    public static let lifetime: TimeInterval = 30

    public let directory: URL

    public init(directory: URL) {
        self.directory = directory
    }

    public func post(_ command: VPNCommand) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let file = directory.appending(path: "\(UUID().uuidString).json")
        try JSONEncoder().encode(command).write(to: file, options: .atomic)
    }

    /// Removes all command files and returns the newest fresh command for each VPN.
    /// The oldest command comes first, so the VPN of the newest command becomes the last used VPN.
    public func drain(now: Date) -> [VPNCommand] {
        let files =
            (try? FileManager.default.contentsOfDirectory(
                at: directory, includingPropertiesForKeys: nil
            )) ?? []

        var newest: [String: VPNCommand] = [:]
        for file in files where file.pathExtension == "json" {
            defer { try? FileManager.default.removeItem(at: file) }
            guard let data = try? Data(contentsOf: file),
                let command = try? JSONDecoder().decode(VPNCommand.self, from: data),
                now.timeIntervalSince(command.issued) <= Self.lifetime
            else { continue }
            if let current = newest[command.serviceID], current.issued >= command.issued { continue }
            newest[command.serviceID] = command
        }
        return newest.values.sorted { $0.issued < $1.issued }
    }
}
