import Foundation

/// A tracked device: its latest reading, whether it is online, and last-known values while offline.
public struct RegisteredDevice: Identifiable, Equatable, Sendable {
    public let id: String
    public var name: String
    public var percent: Int?
    public var state: ChargeState
    public var transport: Transport
    public var isOnline: Bool
    public var lastSeen: Date
}

/// Pure (hardware-free) accumulation of scans into a stable device list. Order of insertion
/// is preserved internally; `sorted` provides the display order.
public struct DeviceRegistry {
    public private(set) var devices: [RegisteredDevice] = []

    /// Consecutive scans a device must miss before it shows offline, at least 1.
    public let missesBeforeOffline: Int
    private var misses: [String: Int] = [:]

    public init(missesBeforeOffline: Int = 1) {
        self.missesBeforeOffline = max(1, missesBeforeOffline)
    }

    /// Upserts scanned devices as online and marks a device offline after `missesBeforeOffline` misses in a row.
    public mutating func merge(scan: [DeviceReading], now: Date) {
        let scannedIDs = Set(scan.map(\.id))

        for reading in scan {
            misses[reading.id] = 0
            if let i = devices.firstIndex(where: { $0.id == reading.id }) {
                devices[i].name = reading.name
                devices[i].percent = reading.percent
                devices[i].state = reading.state
                devices[i].transport = reading.transport
                devices[i].isOnline = true
                devices[i].lastSeen = now
            } else {
                devices.append(RegisteredDevice(
                    id: reading.id, name: reading.name, percent: reading.percent,
                    state: reading.state, transport: reading.transport,
                    isOnline: true, lastSeen: now))
            }
        }

        for i in devices.indices where !scannedIDs.contains(devices[i].id) {
            let id = devices[i].id
            misses[id, default: 0] += 1
            if misses[id, default: 0] >= missesBeforeOffline {
                devices[i].isOnline = false
            }
        }
    }

    /// Display order: online devices first, then by name, then by id (stable, deterministic).
    public var sorted: [RegisteredDevice] {
        devices.sorted { a, b in
            if a.isOnline != b.isOnline { return a.isOnline }
            if a.name != b.name { return a.name < b.name }
            return a.id < b.id
        }
    }

    /// The device to show in the menu bar: the favourite if we're tracking it (online or not),
    /// else the first online device, else the first tracked device, else nil.
    public func primary(favouriteID: String?) -> RegisteredDevice? {
        if let favouriteID, let fav = devices.first(where: { $0.id == favouriteID }) {
            return fav
        }
        let order = sorted
        return order.first(where: { $0.isOnline }) ?? order.first
    }
}

public struct MousePresence {
    public private(set) var mouse: RegisteredDevice?
    public var pollSeconds: Int { mouse?.isOnline == true ? 300 : 60 }

    private var registry = DeviceRegistry()
    private var firstMiss: Date?

    public init() {}

    public mutating func update(_ scan: DeviceScan, now: Date) {
        let matches = scan.readings.filter {
            $0.name.localizedCaseInsensitiveContains("SUPERSTRIKE") && $0.percent != nil
        }
        let current = matches.first(where: { $0.transport == .usb }) ?? matches.first
        if let current {
            if mouse?.id != current.id { registry = DeviceRegistry() }
            firstMiss = nil
            registry.merge(scan: [current], now: now)
        } else {
            guard let mouse, scan.attached.contains(mouse.id) else {
                self = MousePresence()
                return
            }
            if firstMiss == nil { firstMiss = now }
            let elapsed = now.timeIntervalSince(firstMiss ?? now)
            if elapsed < 0 || elapsed >= 120 || now.timeIntervalSince(mouse.lastSeen) > 450 {
                self = MousePresence()
                return
            }
            registry.merge(scan: [], now: now)
        }
        mouse = registry.primary(favouriteID: nil)
    }
}
