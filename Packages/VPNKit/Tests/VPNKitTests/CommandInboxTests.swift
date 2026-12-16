import Foundation
import Testing
import VPNKit

@Suite struct CommandInboxTests {
    let directory: URL
    let inbox: CommandInbox

    init() throws {
        directory = FileManager.default.temporaryDirectory
            .appending(path: "CommandInboxTests-\(UUID().uuidString)")
        inbox = CommandInbox(directory: directory)
    }

    @Test func drainReturnsPostedCommandsOnce() throws {
        let now = Date(timeIntervalSince1970: 1_000)
        try inbox.post(VPNCommand(serviceID: "A", connect: true, issued: now))

        #expect(inbox.drain(now: now) == [VPNCommand(serviceID: "A", connect: true, issued: now)])
        #expect(inbox.drain(now: now).isEmpty)
    }

    @Test func commandsFromTwoWritersAreAllKept() throws {
        let now = Date(timeIntervalSince1970: 1_000)
        let second = CommandInbox(directory: directory)
        try inbox.post(VPNCommand(serviceID: "A", connect: true, issued: now))
        try second.post(VPNCommand(serviceID: "B", connect: false, issued: now))

        #expect(Set(inbox.drain(now: now).map(\.serviceID)) == ["A", "B"])
    }

    @Test func onlyTheNewestCommandForAServiceIsReturned() throws {
        let start = Date(timeIntervalSince1970: 1_000)
        try inbox.post(VPNCommand(serviceID: "A", connect: true, issued: start))
        try inbox.post(VPNCommand(serviceID: "A", connect: false, issued: start.addingTimeInterval(1)))

        let drained = inbox.drain(now: start.addingTimeInterval(2))
        #expect(drained == [VPNCommand(serviceID: "A", connect: false, issued: start.addingTimeInterval(1))])
    }

    @Test func staleCommandsAreDropped() throws {
        let issued = Date(timeIntervalSince1970: 1_000)
        try inbox.post(VPNCommand(serviceID: "A", connect: true, issued: issued))

        // 30 s is the documented lifetime: a command 31 s old must not flip a VPN.
        #expect(inbox.drain(now: issued.addingTimeInterval(31)).isEmpty)
        #expect(inbox.drain(now: issued).isEmpty)
    }

    @Test func drainOnAMissingDirectoryIsEmpty() {
        #expect(inbox.drain(now: .now).isEmpty)
    }
}
