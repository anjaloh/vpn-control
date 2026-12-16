import Testing
import VPNKit

@Suite struct ControlTargetTests {
    let office = VPNService(id: "A", name: "Office", status: .disconnected, isEnabled: true)
    let home = VPNService(id: "B", name: "Home", status: .connected, isEnabled: true)
    let old = VPNService(id: "C", name: "Old", status: .disconnected, isEnabled: false)

    @Test func selectedServiceWins() {
        let target = ControlTarget.resolve(services: [office, home], selectedID: "A", lastUsedID: "B")
        #expect(target == .service(office))
    }

    @Test func missingSelectedServiceIsUnavailableAndDoesNotFallBack() {
        let target = ControlTarget.resolve(services: [office, home], selectedID: "gone", lastUsedID: "B")
        #expect(target == .unavailable)
    }

    @Test func withoutSelectionTheLastUsedServiceWins() {
        let target = ControlTarget.resolve(services: [office, home], selectedID: nil, lastUsedID: "A")
        #expect(target == .service(office))
    }

    @Test func withoutSelectionOrHistoryAConnectedServiceWins() {
        let target = ControlTarget.resolve(services: [office, home], selectedID: nil, lastUsedID: nil)
        #expect(target == .service(home))
    }

    @Test func otherwiseTheFirstEnabledServiceWins() {
        let target = ControlTarget.resolve(services: [old, office], selectedID: nil, lastUsedID: "gone")
        #expect(target == .service(office))
    }

    @Test func withoutAnEnabledServiceTheFirstServiceWins() {
        let older = VPNService(id: "D", name: "Older", status: .disconnected, isEnabled: false)
        let target = ControlTarget.resolve(services: [old, older], selectedID: nil, lastUsedID: nil)
        #expect(target == .service(old))
    }

    @Test func noServicesMeansNoneConfigured() {
        #expect(ControlTarget.resolve(services: [], selectedID: nil, lastUsedID: nil) == .noneConfigured)
    }
}
