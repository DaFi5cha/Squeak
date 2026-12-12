import Foundation
import HIDPPKit

guard CommandLine.arguments.dropFirst().elementsEqual(["list"]) else {
    print("Usage: squeakprobe list")
    exit(2)
}
let scan = HIDPP.scan()
if scan.readings.isEmpty {
    print(scan.attached.isEmpty ? "No Logitech USB control interface" : "No battery reading")
}
for reading in scan.readings {
    guard let percent = reading.percent else { continue }
    print("\(reading.name)  \(percent)%  \(reading.state)  [\(reading.transport.rawValue)]")
}
