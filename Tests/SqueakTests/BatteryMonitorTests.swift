import Foundation
import HIDPPKit
import Testing
@testable import Squeak

@MainActor
struct BatteryMonitorTests {
    private actor Scans {
        private(set) var count = 0

        func read() -> DeviceScan {
            count += 1
            return DeviceScan(attached: [], readings: [])
        }
    }

    @Test func coalescesEventsDuringScanAndDiscardsOldResult() async throws {
        let scans = Scans()
        let monitor = BatteryMonitor { await scans.read() }
        var updates = 0
        monitor.onChange = { _ in updates += 1 }
        monitor.refresh()
        monitor.refresh()
        monitor.connectionChanged()
        monitor.connectionChanged()
        try await Task.sleep(for: .milliseconds(1300))
        #expect(await scans.count == 2)
        #expect(updates == 1)
        #expect(!monitor.scanning)
        monitor.sleep()
    }

    @Test func sleepCancelsPendingWorkAndWakeRequestsOneScan() async throws {
        let scans = Scans()
        let monitor = BatteryMonitor { await scans.read() }
        monitor.connectionChanged()
        monitor.sleep()
        monitor.refresh()
        monitor.connectionChanged()
        try await Task.sleep(for: .milliseconds(500))
        #expect(await scans.count == 0)
        monitor.wake()
        monitor.connectionChanged()
        try await Task.sleep(for: .milliseconds(1300))
        #expect(await scans.count == 1)
        monitor.sleep()
    }

    @Test func receiverThatEnumeratesBeforePairingGetsOneRetry() async throws {
        let scans = Scans()
        let monitor = BatteryMonitor {
            _ = await scans.read()
            return DeviceScan(attached: ["receiver"], readings: [])
        }
        monitor.connectionChanged()
        try await Task.sleep(for: .seconds(5))
        #expect(await scans.count == 2)
        monitor.sleep()
    }
}
