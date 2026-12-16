import Foundation
import Testing
import VPNKit

@Suite struct ConnectionPhaseTests {
    let start = Date(timeIntervalSince1970: 1_000)
    var connect: ConnectionRequest { ConnectionRequest(connect: true, since: start) }
    var disconnect: ConnectionRequest { ConnectionRequest(connect: false, since: start) }

    @Test func aRequestStartsFromEachPhase() {
        #expect(ConnectionPhase.settled.next(.request(connect)) == .requested(connect))
        #expect(ConnectionPhase.requested(disconnect).next(.request(connect)) == .requested(connect))
        #expect(ConnectionPhase.failed(connect: false, message: "x").next(.request(connect)) == .requested(connect))
    }

    // macOS reports the old status for a moment after a request. That status must not end the request.
    @Test func aConnectRequestStaysWhileTheVPNIsStillDisconnected() {
        #expect(ConnectionPhase.requested(connect).next(.status(.disconnected)) == .requested(connect))
    }

    @Test(arguments: [VPNStatus.connecting, .connected, .disconnecting, .unknown])
    func aConnectRequestEndsWhenMacOSReportsAnotherStatus(status: VPNStatus) {
        #expect(ConnectionPhase.requested(connect).next(.status(status)) == .settled)
    }

    @Test func aDisconnectRequestStaysWhileTheVPNIsStillConnected() {
        #expect(ConnectionPhase.requested(disconnect).next(.status(.connected)) == .requested(disconnect))
    }

    @Test(arguments: [VPNStatus.disconnecting, .disconnected, .connecting, .unknown])
    func aDisconnectRequestEndsWhenMacOSReportsAnotherStatus(status: VPNStatus) {
        #expect(ConnectionPhase.requested(disconnect).next(.status(status)) == .settled)
    }

    @Test func aFailureEndsARequestWithTheMessage() {
        #expect(
            ConnectionPhase.requested(connect).next(.failure("No network"))
                == .failed(connect: true, message: "No network"))
        #expect(
            ConnectionPhase.requested(disconnect).next(.failure("Busy"))
                == .failed(connect: false, message: "Busy"))
    }

    // 30 s is the lifetime of a command. After that, no one can do the request anymore.
    @Test func aRequestEndsWhenItIsOlderThan30Seconds() {
        let phase = ConnectionPhase.requested(connect)
        #expect(phase.next(.time(start.addingTimeInterval(30))) == phase)
        #expect(phase.next(.time(start.addingTimeInterval(31))) == .settled)
    }

    @Test func anErrorStaysWhileTheStatusIsTheSameAsAtTheFailure() {
        let failedConnect = ConnectionPhase.failed(connect: true, message: "x")
        let failedDisconnect = ConnectionPhase.failed(connect: false, message: "x")
        #expect(failedConnect.next(.status(.disconnected)) == failedConnect)
        #expect(failedDisconnect.next(.status(.connected)) == failedDisconnect)
        #expect(failedConnect.next(.time(start.addingTimeInterval(1_000))) == failedConnect)
    }

    // For example, the person connects the VPN in System Settings after a failure.
    @Test func anErrorGoesAwayWhenTheStatusChanges() {
        #expect(ConnectionPhase.failed(connect: true, message: "x").next(.status(.connecting)) == .settled)
        #expect(ConnectionPhase.failed(connect: true, message: "x").next(.status(.connected)) == .settled)
        #expect(ConnectionPhase.failed(connect: false, message: "x").next(.status(.disconnected)) == .settled)
    }

    @Test func aSettledPhaseIgnoresAllEventsButARequest() {
        #expect(ConnectionPhase.settled.next(.status(.connected)) == .settled)
        #expect(ConnectionPhase.settled.next(.failure("x")) == .settled)
        #expect(ConnectionPhase.settled.next(.time(start)) == .settled)
    }

    @Test func aRequestShowsItsTransitionInPlaceOfTheOldStatus() {
        #expect(ConnectionPhase.requested(connect).shown(.disconnected) == .connecting)
        #expect(ConnectionPhase.requested(disconnect).shown(.connected) == .disconnecting)
    }

    @Test func theOtherPhasesShowTheStatusFromMacOS() {
        #expect(ConnectionPhase.settled.shown(.connected) == .connected)
        #expect(ConnectionPhase.failed(connect: true, message: "x").shown(.disconnected) == .disconnected)
    }

    @Test func anErrorMessageComesOnlyFromAFailedPhase() {
        #expect(ConnectionPhase.failed(connect: true, message: "No network").errorMessage == "No network")
        #expect(ConnectionPhase.settled.errorMessage == nil)
        #expect(ConnectionPhase.requested(connect).errorMessage == nil)
    }
}

@Suite struct ConnectionPhasesTests {
    let start = Date(timeIntervalSince1970: 1_000)
    let office = VPNService(id: "A", name: "Office", status: .disconnected, isEnabled: true)
    let home = VPNService(id: "B", name: "Home", status: .connected, isEnabled: true)

    @Test func aRequestIsShownAndSharedUntilMacOSReportsAChange() {
        var phases = ConnectionPhases()
        let request = ConnectionRequest(connect: true, since: start)
        phases.apply(.request(request), to: "A")

        phases.update(services: [office, home], now: start)
        #expect(phases.requests == ["A": request])
        #expect(phases.shown([office, home]).map(\.status) == [.connecting, .connected])

        var connecting = office
        connecting.status = .connecting
        phases.update(services: [connecting, home], now: start)
        #expect(phases.requests.isEmpty)
        #expect(phases.shown([connecting, home]).map(\.status) == [.connecting, .connected])
        // A request that ended leaves nothing behind.
        #expect(phases == ConnectionPhases())
    }

    @Test func aFailureGivesAnErrorForThatServiceOnly() {
        var phases = ConnectionPhases()
        phases.apply(.request(ConnectionRequest(connect: true, since: start)), to: "A")
        phases.apply(.failure("No network"), to: "A")
        phases.update(services: [office, home], now: start)

        #expect(phases.errors == ["A": "No network"])
        #expect(phases.requests.isEmpty)
        #expect(phases.shown([office, home]) == [office, home])
    }

    @Test func anOldRequestEndsAtAnUpdate() {
        var phases = ConnectionPhases()
        phases.apply(.request(ConnectionRequest(connect: true, since: start)), to: "A")
        phases.update(services: [office], now: start.addingTimeInterval(31))

        #expect(phases.requests.isEmpty)
        #expect(phases.shown([office]) == [office])
    }

    @Test func aServiceThatMacOSRemovedLosesItsPhase() {
        var phases = ConnectionPhases()
        phases.apply(.request(ConnectionRequest(connect: true, since: start)), to: "A")
        phases.apply(.failure("x"), to: "A")
        phases.apply(.request(ConnectionRequest(connect: false, since: start)), to: "B")
        phases.update(services: [home], now: start)

        #expect(phases.errors.isEmpty)
        #expect(phases.requests == ["B": ConnectionRequest(connect: false, since: start)])
    }

    @Test func phasesFromSharedRequestsShowTheSameStatus() {
        let request = ConnectionRequest(connect: true, since: start)
        var phases = ConnectionPhases(requests: ["A": request])
        phases.update(services: [office, home], now: start)

        #expect(phases.shown([office, home]).map(\.status) == [.connecting, .connected])
    }
}
