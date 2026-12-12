import AppKit
import Testing
@testable import Squeak

@MainActor
struct MouseIconTests {
    private func render(_ percent: Int, charging: Bool = false) throws -> NSBitmapImageRep {
        let image = NSImage.mouseBattery(percent: percent, charging: charging)
        #expect(image.isTemplate)
        let data = try #require(image.tiffRepresentation)
        return try #require(NSBitmapImageRep(data: data))
    }

    @Test func chargeRisesFromBottomAndLeavesWheelDistinct() throws {
        let empty = try render(0)
        let half = try render(50)
        let full = try render(100)
        // Bitmap rows start at the top. Sample the body away from its antialiased edges.
        #expect(empty.colorAt(x: 6, y: 12)?.alphaComponent == 0)
        #expect(half.colorAt(x: 6, y: 12)?.alphaComponent == 1)
        #expect(half.colorAt(x: 4, y: 7)?.alphaComponent == 0)
        #expect(full.colorAt(x: 4, y: 7)?.alphaComponent == 1)
        #expect(full.colorAt(x: 5, y: 5)?.alphaComponent == 0)
        #expect(full.colorAt(x: 6, y: 5)?.alphaComponent == 1)
    }

    @Test func chargingAddsBoltAlongsideMouse() throws {
        let normal = try render(50)
        let charging = try render(50, charging: true)
        #expect(charging.pixelsHigh == normal.pixelsHigh)
        let extra = normal.pixelsWide..<charging.pixelsWide
        #expect(extra.contains { x in
            (0..<charging.pixelsHigh).contains { y in
                (charging.colorAt(x: x, y: y)?.alphaComponent ?? 0) > 0.5
            }
        })
    }
}
