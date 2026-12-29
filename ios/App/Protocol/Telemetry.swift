import Foundation

/// Live values from the cluster. Nil means "not known" and renders as an em
/// dash: showing 0 would be inventing data.
struct Telemetry: Equatable {
    static let fuelBarMax = 6
    static let staleAfter: TimeInterval = 10

    var speedKmh: Int?
    var odometerKm: Double?
    var odometerAtConnectKm: Double?
    var fuelBars: Int?
    var averageSpeedKmh: Int?
    var topSpeedKmh: Int?
    var engineRPM: Int?
    var engineTempC: Int?
    var serviceDue: Bool?
    var milOn: Bool?
    var milBlinkCode: Int?
    var timeTo60Sec: Double?
    var softwareVersion: String?
    var batteryVolts: Double?
    var averageEconomyKmpl: Int?
    var instantEconomyKmpl: Int?
    var distanceToEmptyKm: Int?
    var lastFrameAt: Date?

    /// Nil if the odometer went backwards (cluster reset or swap).
    var connectedDistanceKm: Double? {
        guard let start = odometerAtConnectKm, let now = odometerKm, now >= start else { return nil }
        return now - start
    }

    func isFresh(at now: Date) -> Bool {
        guard let lastFrameAt else { return false }
        return now.timeIntervalSince(lastFrameAt) < Self.staleAfter
    }

    /// Fold in one frame. Only fields the frame carries are touched.
    mutating func apply(_ frame: DecodedFrame, at now: Date) {
        lastFrameAt = now
        let v = frame.values
        switch frame.dataID {
        case 0x10:
            speedKmh = v[.speed] ?? speedKmh
            if let raw = v[.odometer] {
                let km = Double(raw) / 10
                odometerKm = km
                if odometerAtConnectKm == nil { odometerAtConnectKm = km }
            }
            // Low nibble, and out-of-range is dropped rather than clamped: the
            // cluster sent 7 while its own display read FUEL EMPTY, so clamping
            // to 6 would show a full tank on an empty one.
            fuelBars = v[.fuelLevel].map { $0 & 0x0F }.flatMap { $0 <= Self.fuelBarMax ? $0 : nil }
            averageSpeedKmh = v[.averageSpeed] ?? averageSpeedKmh
            topSpeedKmh = v[.topSpeed] ?? topSpeedKmh
            engineRPM = v[.engineRPM] ?? engineRPM
            timeTo60Sec = v[.timeTo60].map { Double($0) / 10 } ?? timeTo60Sec
        case 0x11:
            serviceDue = v[.serviceReminder].map { $0 != 0 } ?? serviceDue
            milOn = v[.vehicleDiagnostics].map { $0 & 0x04 != 0 } ?? milOn
            milBlinkCode = v[.milBlinkCode] ?? milBlinkCode
            softwareVersion = v[.softwareVersion].map { String(format: "0x%X", $0) } ?? softwareVersion
        case 0x18:
            engineTempC = v[.engineTemperature] ?? engineTempC
            batteryVolts = v[.batteryVoltage].map { Double($0) / 10 } ?? batteryVolts
        case 0x19:
            averageEconomyKmpl = v[.averageEconomy] ?? averageEconomyKmpl
            instantEconomyKmpl = v[.instantEconomy] ?? instantEconomyKmpl
            distanceToEmptyKm = v[.distanceToEmpty] ?? distanceToEmptyKm
        default:
            break
        }
    }
}
