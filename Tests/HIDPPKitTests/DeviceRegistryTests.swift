import Foundation
import Testing
@testable import HIDPPKit

struct DeviceRegistryTests {
    private let t0 = Date(timeIntervalSince1970: 1_000_000)
    private let t1 = Date(timeIntervalSince1970: 1_000_060)

    private func reading(_ id: String, _ name: String, _ pct: Int?,
                         _ state: ChargeState = .discharging,
                         _ transport: Transport = .receiver) -> DeviceReading {
        DeviceReading(id: id, name: name, percent: pct, state: state, transport: transport)
    }

    @Test func testMergeAddsScannedDevicesAsOnline() {
        var reg = DeviceRegistry()
        reg.merge(scan: [reading("U:1", "G502 X", 81)], now: t0)
        #expect(reg.devices.count == 1)
        let d = reg.devices[0]
        #expect(d.id == "U:1")
        #expect(d.percent == 81)
        #expect(d.isOnline)
        #expect(d.lastSeen == t0)
    }

    @Test func testMergeUpdatesExistingDevice() {
        var reg = DeviceRegistry()
        reg.merge(scan: [reading("U:1", "G502 X", 81)], now: t0)
        reg.merge(scan: [reading("U:1", "G502 X", 79, .charging)], now: t1)
        #expect(reg.devices.count == 1)
        #expect(reg.devices[0].percent == 79)
        #expect(reg.devices[0].state == .charging)
        #expect(reg.devices[0].lastSeen == t1)
        #expect(reg.devices[0].isOnline)
    }

    @Test func testMissingDeviceGoesOfflineButKeepsLastKnown() {
        var reg = DeviceRegistry()
        reg.merge(scan: [reading("U:1", "G502 X", 81)], now: t0)
        reg.merge(scan: [], now: t1)
        #expect(reg.devices.count == 1)
        #expect(!reg.devices[0].isOnline)
        #expect(reg.devices[0].percent == 81)   // retained
        #expect(reg.devices[0].lastSeen == t0)  // not refreshed
    }

    @Test func testDeviceComesBackOnline() {
        var reg = DeviceRegistry()
        reg.merge(scan: [reading("U:1", "G502 X", 81)], now: t0)
        reg.merge(scan: [], now: t1)
        reg.merge(scan: [reading("U:1", "G502 X", 60)], now: t1)
        #expect(reg.devices[0].isOnline)
        #expect(reg.devices[0].percent == 60)
    }

    @Test func testSortedOnlineBeforeOfflineThenByName() {
        var reg = DeviceRegistry()
        reg.merge(scan: [reading("U:z", "Zeta", 50), reading("U:a", "Alpha", 50)], now: t0)
        reg.merge(scan: [reading("U:a", "Alpha", 50)], now: t1)  // Zeta now offline
        let order = reg.sorted.map(\.name)
        #expect(order == ["Alpha", "Zeta"])  // online Alpha first, offline Zeta last
    }

    @Test func testPrimaryFavouriteWinsEvenWhenOffline() {
        var reg = DeviceRegistry()
        reg.merge(scan: [reading("U:1", "G502 X", 81), reading("U:2", "MX", 50)], now: t0)
        reg.merge(scan: [reading("U:2", "MX", 50)], now: t1)  // U:1 offline
        #expect(reg.primary(favouriteID: "U:1")?.id == "U:1")
    }

    @Test func testPrimaryFallsBackToFirstOnlineWhenNoFavourite() {
        var reg = DeviceRegistry()
        reg.merge(scan: [reading("U:1", "G502 X", 81), reading("U:2", "MX", 50)], now: t0)
        reg.merge(scan: [reading("U:2", "MX", 50)], now: t1)  // U:1 offline
        #expect(reg.primary(favouriteID: nil)?.id == "U:2")  // first online
    }

    @Test func testPrimaryFallsBackToFirstOnlineWhenFavouriteUnknown() {
        var reg = DeviceRegistry()
        reg.merge(scan: [reading("U:2", "MX", 50)], now: t0)
        #expect(reg.primary(favouriteID: "U:gone")?.id == "U:2")
    }

    @Test func testPrimaryNilWhenEmpty() {
        let reg = DeviceRegistry()
        #expect(reg.primary(favouriteID: nil) == nil)
    }

    @Test func testOneMissStaysOnlineWhenTwoRequired() {
        var reg = DeviceRegistry(missesBeforeOffline: 2)
        reg.merge(scan: [reading("U:1", "G502 X", 81)], now: t0)
        reg.merge(scan: [], now: t1)
        #expect(reg.devices[0].isOnline)
        #expect(reg.devices[0].percent == 81)
        #expect(reg.devices[0].lastSeen == t0)
    }

    @Test func testSecondConsecutiveMissGoesOffline() {
        var reg = DeviceRegistry(missesBeforeOffline: 2)
        reg.merge(scan: [reading("U:1", "G502 X", 81)], now: t0)
        reg.merge(scan: [], now: t1)
        reg.merge(scan: [], now: t1)
        #expect(!reg.devices[0].isOnline)
        #expect(reg.devices[0].percent == 81)
    }

    @Test func testSeenDeviceResetsMissCount() {
        var reg = DeviceRegistry(missesBeforeOffline: 2)
        reg.merge(scan: [reading("U:1", "G502 X", 81)], now: t0)
        reg.merge(scan: [], now: t1)
        reg.merge(scan: [reading("U:1", "G502 X", 80)], now: t1)
        reg.merge(scan: [], now: t1)
        #expect(reg.devices[0].isOnline)
    }

    @Test func testMissesBeforeOfflineClampsToAtLeastOne() {
        var reg = DeviceRegistry(missesBeforeOffline: 0)
        #expect(reg.missesBeforeOffline == 1)
        reg.merge(scan: [reading("U:1", "G502 X", 81)], now: t0)
        reg.merge(scan: [], now: t1)
        #expect(!reg.devices[0].isOnline)
    }
}
