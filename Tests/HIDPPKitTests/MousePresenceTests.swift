import Foundation
import Testing
@testable import HIDPPKit

struct MousePresenceTests {
    private let start = Date(timeIntervalSince1970: 0)
    private let unplugged = DeviceScan(attached: [], readings: [])
    private let asleep = DeviceScan(attached: ["receiver"], readings: [])
    private let mouse = DeviceReading(id: "receiver", name: "PRO X2 SUPERSTRIKE",
                                      percent: 42, state: .discharging, transport: .receiver)
    private var awake: DeviceScan { DeviceScan(attached: ["receiver"], readings: [mouse]) }

    @Test func launchAndReconnect() {
        var state = MousePresence()
        state.update(unplugged, now: start)
        #expect(state.mouse == nil)
        #expect(state.pollSeconds == 60)
        state.update(awake, now: start)
        #expect(state.mouse?.percent == 42)
        #expect(state.pollSeconds == 300)
        state.update(unplugged, now: start)
        #expect(state.mouse == nil)
        #expect(state.pollSeconds == 60)
        state.update(awake, now: start)
        #expect(state.mouse?.isOnline == true)
    }

    @Test func ignoreOtherDevicesEvenIfAnotherReceiverStaysConnected() {
        let other = DeviceReading(id: "other", name: "Keyboard", percent: 90,
                                  state: .discharging, transport: .receiver)
        var state = MousePresence()
        state.update(awake, now: start)
        state.update(DeviceScan(attached: ["other"], readings: [other]), now: start)
        #expect(state.mouse == nil)
    }

    @Test func standbyGraceSurvivesManualRefreshAndExpires() {
        var state = MousePresence()
        state.update(awake, now: start)
        for seconds in [300, 301, 360, 419] {
            state.update(asleep, now: start.addingTimeInterval(Double(seconds)))
            #expect(state.mouse?.isOnline == false)
            #expect(state.mouse?.percent == 42)
            #expect(state.mouse?.lastSeen == start)
            #expect(state.pollSeconds == 60)
        }
        state.update(asleep, now: start.addingTimeInterval(420))
        #expect(state.mouse == nil)
        state.update(awake, now: start.addingTimeInterval(480))
        #expect(state.mouse?.isOnline == true)
        #expect(state.pollSeconds == 300)
    }

    @Test func longSleepExpiresStaleValuesAndShortMissResetsOnRecovery() {
        var state = MousePresence()
        state.update(awake, now: start)
        state.update(asleep, now: start.addingTimeInterval(300))
        state.update(awake, now: start.addingTimeInterval(360))
        state.update(asleep, now: start.addingTimeInterval(660))
        #expect(state.mouse?.percent == 42)
        state.update(asleep, now: start.addingTimeInterval(3600))
        #expect(state.mouse == nil)
    }

    @Test func chargingCableTakesPrecedenceAndCanBeRemoved() {
        let cable = DeviceReading(id: "cable", name: "PRO X2 SUPERSTRIKE", percent: 43,
                                  state: .charging, transport: .usb)
        var state = MousePresence()
        state.update(DeviceScan(attached: ["receiver", "cable"], readings: [mouse, cable]), now: start)
        #expect(state.mouse?.state == .charging)
        #expect(state.mouse?.percent == 43)
        state.update(awake, now: start)
        #expect(state.mouse?.state == .discharging)
    }
}
