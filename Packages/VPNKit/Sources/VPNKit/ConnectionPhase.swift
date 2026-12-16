import Foundation

/// A request to connect or disconnect one VPN, with the time of the request.
public struct ConnectionRequest: Codable, Hashable, Sendable {
    public let connect: Bool
    public let since: Date

    public init(connect: Bool, since: Date) {
        self.connect = connect
        self.since = since
    }

    /// The status that the VPN has before macOS starts to do the request.
    var statusBefore: VPNStatus { connect ? .disconnected : .connected }
}

/// Where one VPN is between a request and its result.
///
/// The status from macOS does not show a request immediately, and it never shows
/// a failure. This type adds those two facts to the status.
public enum ConnectionPhase: Equatable, Sendable {
    /// No request is open. The status from macOS is the full truth.
    case settled
    /// The person asked, and macOS did not report a change yet.
    case requested(ConnectionRequest)
    /// macOS refused the request.
    case failed(connect: Bool, message: String)

    public enum Event: Equatable, Sendable {
        case request(ConnectionRequest)
        case status(VPNStatus)
        case failure(String)
        case time(Date)
    }

    /// A request that is older than this ends. It is the lifetime of a command:
    /// after that time, no one can do the request anymore.
    public static let timeout = CommandInbox.lifetime

    public func next(_ event: Event) -> ConnectionPhase {
        switch (self, event) {
        case let (_, .request(request)):
            .requested(request)
        case let (.requested(request), .status(status)):
            status == request.statusBefore ? self : .settled
        case let (.requested(request), .failure(message)):
            .failed(connect: request.connect, message: message)
        case let (.requested(request), .time(now)):
            now.timeIntervalSince(request.since) > Self.timeout ? .settled : self
        case let (.failed(connect, _), .status(status)):
            status == ConnectionRequest(connect: connect, since: .distantPast).statusBefore ? self : .settled
        case (.failed, .failure), (.failed, .time), (.settled, _):
            self
        }
    }

    /// The status to show to the person.
    public func shown(_ status: VPNStatus) -> VPNStatus {
        guard case let .requested(request) = self else { return status }
        return request.connect ? .connecting : .disconnecting
    }

    public var errorMessage: String? {
        guard case let .failed(_, message) = self else { return nil }
        return message
    }
}

/// The phases of all VPNs. Only VPNs with an open request or an error have an entry.
public struct ConnectionPhases: Equatable, Sendable {
    private var phases: [String: ConnectionPhase]

    public init(requests: [String: ConnectionRequest] = [:]) {
        phases = requests.mapValues(ConnectionPhase.requested)
    }

    public mutating func apply(_ event: ConnectionPhase.Event, to id: String) {
        let phase = (phases[id] ?? .settled).next(event)
        phases[id] = phase == .settled ? nil : phase
    }

    /// Gives each phase the status from macOS and the time. Removes the VPNs that macOS removed.
    public mutating func update(services: [VPNService], now: Date) {
        let ids = Set(services.map(\.id))
        phases = phases.filter { ids.contains($0.key) }
        for service in services {
            apply(.status(service.status), to: service.id)
            apply(.time(now), to: service.id)
        }
    }

    /// The open requests, for the shared snapshot.
    public var requests: [String: ConnectionRequest] {
        phases.compactMapValues { phase in
            guard case let .requested(request) = phase else { return nil }
            return request
        }
    }

    public var errors: [String: String] {
        phases.compactMapValues(\.errorMessage)
    }

    /// The services with the status to show to the person.
    public func shown(_ services: [VPNService]) -> [VPNService] {
        services.map { service in
            var service = service
            service.status = (phases[service.id] ?? .settled).shown(service.status)
            return service
        }
    }
}
