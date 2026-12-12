import Testing
@testable import HIDPPKit

struct HIDPPTests {
    @Test func chargeStatusDependsOnFeature() {
        let reply: [UInt8] = [0x10, 1, 4, 0x11, 42, 0, 2]
        #expect(BatteryFeature.unified.decode(reply)?.state == .charging)
        #expect(BatteryFeature.legacy.decode(reply)?.state == .full)
        #expect(BatteryFeature.unified.decode(reply)?.percent == 42)
        #expect(BatteryFeature.unified.decode([0x10, 1, 4, 0x11, 100, 0, 3])?.state == .full)
        #expect(BatteryFeature.unified.decode([0x10, 1, 4, 0x11, 99, 0, 0])?.state == .discharging)
        #expect(BatteryFeature.unified.decode([0x10, 1, 4, 0x11, 50, 0, 1])?.state == .charging)
    }

    @Test func invalidReadingsAreRejected() {
        for feature in [BatteryFeature.unified, .legacy] {
            #expect(feature.decode([]) == nil)
            #expect(feature.decode([0x10, 1, 4, 0x11, 101, 0, 0]) == nil)
            #expect(feature.decode([0x10, 1, 4, 0x11, 0, 0, 0]) == nil)
        }
    }

    @Test func repliesMustMatchTheOutstandingRequest() {
        let request = Request(slot: 1, feature: 4, functionAndTag: 0x11)
        #expect(request.matches([0x10, 1, 4, 0x11, 42, 0, 0]))
        #expect(request.matches([0x11, 1, 4, 0x11] + Array(repeating: 0, count: 16)))
        #expect(!request.matches([0x10, 1, 4, 0x11]))
        #expect(!request.matches([0x10, 2, 4, 0x11, 42, 0, 0]))
        #expect(!request.matches([0x10, 1, 5, 0x11, 42, 0, 0]))
        #expect(!request.matches([0x10, 1, 4, 0x12, 42, 0, 0]))
        #expect(!request.matches([0x10, 1, 4, 0x01, 42, 0, 0]))
        #expect(!request.matches([0x10, 1, 0x8F, 4, 0x11, 8, 0]))
        #expect(request.matches([0x10, 1, 0x8F, 4, 0x11, 2, 0]))
    }
}
