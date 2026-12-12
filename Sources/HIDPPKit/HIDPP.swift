import Foundation
import IOKit.hid

public enum ChargeState: Equatable, Sendable {
    case discharging, charging, full, unknown

    public var isOnPower: Bool { self == .charging || self == .full }
}

public enum Transport: String, Sendable, Equatable {
    case receiver, usb
}

public struct DeviceReading: Sendable, Equatable {
    public let id: String
    public let name: String
    public let percent: Int?
    public let state: ChargeState
    public let transport: Transport

    public init(id: String, name: String, percent: Int?, state: ChargeState, transport: Transport) {
        self.id = id
        self.name = name
        self.percent = percent
        self.state = state
        self.transport = transport
    }
}

public struct DeviceScan: Sendable {
    public let attached: Set<String>
    public let readings: [DeviceReading]

    public init(attached: Set<String>, readings: [DeviceReading]) {
        self.attached = attached
        self.readings = readings
    }
}

public enum HIDPP {
    static func manager() -> IOHIDManager {
        let manager = IOHIDManagerCreate(kCFAllocatorDefault, 0)
        let match: [String: Any] = [
            kIOHIDVendorIDKey: 0x046D,
            kIOHIDPrimaryUsagePageKey: 0xFF00,
            kIOHIDTransportKey: kIOHIDTransportUSBValue
        ]
        IOHIDManagerSetDeviceMatching(manager, match as CFDictionary)
        return manager
    }

    public static func scan() -> DeviceScan {
        // Fresh handles avoid retaining a disconnected receiver across sleep or USB re-enumeration.
        let manager = manager()
        let devices = IOHIDManagerCopyDevices(manager) as? Set<IOHIDDevice> ?? []
        var attached = Set<String>()
        var readings: [DeviceReading] = []
        for device in devices {
            var entry: UInt64 = 0
            guard IORegistryEntryGetRegistryEntryID(IOHIDDeviceGetService(device), &entry) == KERN_SUCCESS else { continue }
            let id = String(entry)
            attached.insert(id)
            guard let channel = Channel(device) else { continue }
            defer { channel.close() }
            if let reading = channel.read(id: id) { readings.append(reading) }
        }
        return DeviceScan(attached: attached, readings: readings)
    }
}

enum BatteryFeature: UInt16 {
    case unified = 0x1004
    case legacy = 0x1000

    var function: UInt8 { self == .unified ? 1 : 0 }

    func decode(_ reply: [UInt8]) -> (percent: Int, state: ChargeState)? {
        guard reply.count >= 7, (1...100).contains(reply[4]) else { return nil }
        let state: ChargeState
        switch (self, reply[6]) {
        case (_, 0): state = .discharging
        case (_, 1), (.unified, 2): state = .charging
        case (.unified, 3), (.legacy, 2): state = .full
        default: state = .unknown
        }
        return (Int(reply[4]), state)
    }
}

struct Request {
    let slot: UInt8
    let feature: UInt8
    let functionAndTag: UInt8

    func matches(_ bytes: [UInt8]) -> Bool {
        guard (bytes.count == 7 && bytes[0] == 0x10) || (bytes.count == 20 && bytes[0] == 0x11),
              bytes[1] == slot else { return false }
        if bytes[2] == 0x8F || bytes[2] == 0xFF {
            // A short BUSY acknowledgement can precede the real long reply.
            return bytes[3] == feature && bytes[4] == functionAndTag && bytes[5] != 0x08
        }
        return bytes[2] == feature && bytes[3] == functionAndTag
    }
}

// One caller owns the channel. The IOKit callback only touches the locked pending reply.
private final class Channel: @unchecked Sendable {
    private let device: IOHIDDevice
    private let buffer = UnsafeMutablePointer<UInt8>.allocate(capacity: 64)
    private let lock = NSLock()
    private var pending: Request?
    private var reply: [UInt8]?
    private let ready = DispatchSemaphore(value: 0)
    private var slot: UInt8 = 1
    private var tag: UInt8 = 0

    init?(_ device: IOHIDDevice) {
        self.device = device
        guard IOHIDDeviceOpen(device, 0) == kIOReturnSuccess else { return nil }
        IOHIDDeviceRegisterInputReportCallback(device, buffer, 64, { context, result, _, _, _, data, length in
            guard result == kIOReturnSuccess, let context, length == 7 || length == 20 else { return }
            let channel = Unmanaged<Channel>.fromOpaque(context).takeUnretainedValue()
            channel.receive(Array(UnsafeBufferPointer(start: data, count: length)))
        }, Unmanaged.passUnretained(self).toOpaque())
        IOHIDDeviceSetDispatchQueue(device, DispatchQueue(label: "kiwi.ap.squeak.replies"))
        // IOKit owns the callback context and report buffer until cancellation completes.
        IOHIDDeviceSetCancelHandler(device) { [self] in withExtendedLifetime(self) {} }
        IOHIDDeviceActivate(device)
    }

    func close() {
        IOHIDDeviceClose(device, 0)
        IOHIDDeviceCancel(device)
    }

    deinit { buffer.deallocate() }

    private func receive(_ bytes: [UInt8]) {
        lock.withLock {
            guard pending?.matches(bytes) == true else { return }
            pending = nil
            reply = bytes
            ready.signal()
        }
    }

    private func request(_ feature: UInt8, _ function: UInt8, _ a: UInt8 = 0, _ b: UInt8 = 0) -> [UInt8]? {
        tag = tag % 15 + 1
        let request = Request(slot: slot, feature: feature, functionAndTag: function << 4 | tag)
        let frame: [UInt8] = [0x10, slot, feature, request.functionAndTag, a, b, 0]
        lock.withLock {
            pending = request
            reply = nil
        }
        let sent = frame.withUnsafeBufferPointer {
            IOHIDDeviceSetReport(device, kIOHIDReportTypeOutput, 0x10, $0.baseAddress!, $0.count)
        }
        guard sent == kIOReturnSuccess, ready.wait(timeout: .now() + 1.2) == .success else {
            lock.withLock {
                if pending == nil { _ = ready.wait(timeout: .now()) }
                pending = nil
            }
            return nil
        }
        guard let bytes = lock.withLock({ reply }), bytes[2] == feature else { return nil }
        return bytes
    }

    private func index(_ feature: UInt16) -> UInt8? {
        guard let answer = request(0, 0, UInt8(feature >> 8), UInt8(feature & 0xFF)),
              (1...0xFE).contains(answer[4]), answer[4] != 0x8F else { return nil }
        return answer[4]
    }

    private func deviceName() -> String? {
        guard let feature = index(0x0005), let count = request(feature, 0)?[4],
              (1...64).contains(count) else { return nil }
        var bytes: [UInt8] = []
        while bytes.count < count {
            guard let chunk = request(feature, 1, UInt8(bytes.count)) else { return nil }
            bytes.append(contentsOf: chunk.dropFirst(4))
        }
        return String(bytes: bytes.prefix(Int(count)), encoding: .ascii)?.trimmingCharacters(in: .whitespaces)
    }

    func read(id: String) -> DeviceReading? {
        let product = IOHIDDeviceGetProperty(device, kIOHIDProductKey as CFString) as? String ?? ""
        let direct = product.localizedCaseInsensitiveContains("SUPERSTRIKE")
        for address: UInt8 in direct ? [0xFF, 1] : [1, 0xFF] {
            slot = address
            for battery in [BatteryFeature.unified, .legacy] {
                guard let feature = index(battery.rawValue),
                      let reply = request(feature, battery.function),
                      let reading = battery.decode(reply) else { continue }
                let name = deviceName() ?? product
                return DeviceReading(id: id, name: name, percent: reading.percent,
                                     state: reading.state, transport: slot == 1 ? .receiver : .usb)
            }
        }
        return nil
    }
}
