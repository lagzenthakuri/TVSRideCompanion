import XCTest
@testable import TVSRide

final class ProtocolTests: XCTestCase {
    /// A real `5A 10` frame from an Ntorq 125: 16,593.0 km on the cluster.
    private let sm1: [UInt8] = [
        0x5A, 0x10, 0x00, 0x02, 0x88, 0x2A, 0x02, 0x00, 0x00, 0x00,
        0x09, 0x50, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0xFF,
    ]

    private func telemetry(_ frames: [UInt8]...) -> Telemetry {
        var t = Telemetry()
        for f in frames {
            if let decoded = FrameDecoder.decode(f) { t.apply(decoded, at: Date()) }
        }
        return t
    }

    private func frame(_ id: UInt8, _ bytes: [Int: UInt8]) -> [UInt8] {
        var f = [UInt8](repeating: 0, count: 20)
        f[0] = 0x5A
        f[1] = id
        f[19] = 0xFF
        for (i, b) in bytes { f[i] = b }
        return f
    }

    // MARK: Inbound

    func testOdometerIsBigEndianAndScaledOnce() throws {
        let km = try XCTUnwrap(telemetry(sm1).odometerKm)
        XCTAssertEqual(km, 16_593.0, accuracy: 0.001)
    }

    func testFieldPastTheEndIsNil() {
        XCTAssertNil(FieldSpec(field: .odometer, offset: 19, length: 3).read(sm1))
    }

    func testFuelUsesLowNibbleAndDropsOutOfRange() {
        XCTAssertEqual(telemetry(frame(0x10, [6: 0x12])).fuelBars, 2)
        XCTAssertEqual(telemetry(frame(0x10, [6: 0x06])).fuelBars, 6)
        XCTAssertNil(telemetry(frame(0x10, [6: 0x07])).fuelBars, "7 was sent on an empty tank")
        XCTAssertNil(telemetry(frame(0x10, [6: 0x03]), frame(0x10, [6: 0x07])).fuelBars)
    }

    func testRPMIsTwoBytes() {
        XCTAssertEqual(telemetry(frame(0x10, [17: 0x12, 18: 0x34])).engineRPM, 0x1234)
    }

    func testOtherFramesDoNotBlankSpeed() {
        let t = telemetry(frame(0x10, [2: 42]), frame(0x18, [8: 90]), frame(0x11, [4: 1, 8: 3, 10: 0x04]))
        XCTAssertEqual(t.speedKmh, 42)
        XCTAssertEqual(t.engineTempC, 90)
        XCTAssertEqual(t.serviceDue, true)
        XCTAssertEqual(t.milOn, true)
        XCTAssertEqual(t.milBlinkCode, 3)
    }

    func testSecondaryTelemetry() {
        let t = telemetry(
            frame(0x10, [13: 73]), frame(0x11, [7: 0x1F]),
            frame(0x18, [11: 126]), frame(0x19, [8: 41, 9: 38, 11: 0x01, 12: 0x02])
        )
        XCTAssertEqual(t.timeTo60Sec, 7.3)
        XCTAssertEqual(t.softwareVersion, "0x1F")
        XCTAssertEqual(t.batteryVolts, 12.6)
        XCTAssertEqual(t.averageEconomyKmpl, 41)
        XCTAssertEqual(t.instantEconomyKmpl, 38)
        XCTAssertEqual(t.distanceToEmptyKm, 258)
    }

    func testMalformedFramesAreRejected() {
        XCTAssertNil(FrameDecoder.decode([UInt8](repeating: 0, count: 20)))
        XCTAssertNil(FrameDecoder.decode([0x5A, 0x10]))
        XCTAssertNil(FrameDecoder.decode([]))
    }

    func testUnknownIDInventsNothing() {
        let t = telemetry(frame(0x16, [2: 99]))
        XCTAssertNil(t.speedKmh)
        XCTAssertNotNil(t.lastFrameAt)
    }

    func testConnectedDistance() throws {
        let later = frame(0x10, [3: 0x02, 4: 0x88, 5: 0x3E]) // +20 tenths
        XCTAssertEqual(try XCTUnwrap(telemetry(sm1, later).connectedDistanceKm), 2.0, accuracy: 0.001)
        XCTAssertNil(telemetry(later, sm1).connectedDistanceKm, "backwards is not a negative ride")
    }

    func testStaleness() {
        let t = telemetry(sm1)
        XCTAssertTrue(t.isFresh(at: Date()))
        XCTAssertFalse(t.isFresh(at: Date().addingTimeInterval(11)))
        XCTAssertFalse(Telemetry().isFresh(at: Date()))
    }

    // MARK: Keepalive

    private func ping(hour: Int, minute: Int = 35, second: Int = 19) throws -> [UInt8] {
        let utc = try XCTUnwrap(TimeZone(identifier: "UTC"))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = utc
        let date = try XCTUnwrap(calendar.date(from: DateComponents(
            year: 2026, month: 10, day: 13, hour: hour, minute: minute, second: second
        )))
        return Outbound.keepalive(now: date, timeZone: utc, signalBars: 3, batteryBars: 4)
    }

    func testKeepaliveLayout() throws {
        XCTAssertEqual(try ping(hour: 13), [
            0x5B, 0x4A, 0x34, 0, 0, 2, 1, 35, 19, 1, 0, 0, 13, 10, 26, 0, 0, 0, 0, 0xFF,
        ])
    }

    func testKeepaliveUsesTwelveHourClock() throws {
        for hour in 0..<24 {
            let b = try ping(hour: hour)
            XCTAssertEqual(Int(b[6]), hour % 12 == 0 ? 12 : hour % 12)
            XCTAssertEqual(b[9], hour < 12 ? 0 : 1)
        }
    }

    // MARK: Text

    func testRiderNameFrame() {
        XCTAssertEqual(
            Outbound.riderName("Aarav"),
            [0x5B, 0x52] + Array("Aarav".utf8) + [UInt8](repeating: 0, count: 12) + [0xFF]
        )
        let long = Outbound.riderName("Example Rider Name Long")
        XCTAssertEqual(long.count, 20)
        XCTAssertEqual(Array(long[2..<19]), Array("Example Rider Nam".utf8))
        XCTAssertEqual(long[19], 0xFF)
    }

    func testSanitizeMatchesAndroid() {
        XCTAssertEqual(Outbound.sanitize("Example Road - Hill Route"), "Example Road - Hi")
        XCTAssertEqual(Outbound.sanitize("a/b,c.d"), "a b c d")
        XCTAssertEqual(Outbound.sanitize("NH-44"), "NH-44")
        XCTAssertEqual(Outbound.sanitize("a - b / c"), "a - b c")
        XCTAssertEqual(Outbound.sanitize("a   b"), "a b")
        XCTAssertEqual(Outbound.sanitize("---///"), "---")
        XCTAssertEqual(Outbound.sanitize("José"), "Jose")
        XCTAssertEqual(Outbound.sanitize("Hi 🙂 there"), "Hi X there")
        XCTAssertEqual(Outbound.sanitize("NH44 தென் கிழக்கு"), "NH44")
        XCTAssertEqual(Outbound.sanitize("   "), "")
    }

    // MARK: Discovery

    func testClusterNames() {
        XCTAssertTrue(ClusterName.matches("TVSBT1234"))
        XCTAssertTrue(ClusterName.matches("tvs bt 1"))
        XCTAssertFalse(ClusterName.matches("TVS Speaker"))
    }
}
