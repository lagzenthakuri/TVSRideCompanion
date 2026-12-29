import Foundation

/// Telemetry and the alerts derived from it. Separate from ClusterLink so that
/// frames redraw only the views that show them.
final class LiveData: ObservableObject {
    @Published private(set) var telemetry = Telemetry()
    @Published private(set) var thermalAlert: String?
    @Published private(set) var lowFuelAlert: String?

    /// Frames arrive far faster than the UI needs. They fold in here and are
    /// published at most ten times a second.
    private var pending = Telemetry()
    private var lastPublish = Date.distantPast
    private var thermal = ThermalRule()
    private var lowFuel = LowFuelRule()

    var connectedDistanceKm: Double? { pending.connectedDistanceKm }

    func reset() {
        pending = Telemetry()
        telemetry = pending
        thermal = ThermalRule()
        lowFuel = LowFuelRule()
        thermalAlert = nil
        lowFuelAlert = nil
    }

    func apply(_ frame: DecodedFrame, at now: Date) {
        pending.apply(frame, at: now)
        if frame.dataID == 0x10, lowFuel.next(pending.fuelBars) { lowFuelAlert = "LOW FUEL" }
        if frame.dataID == 0x18, let temp = frame.values[.engineTemperature] {
            let events = thermal.onReading(temp, now: now)
            if !events.isEmpty { thermalAlert = events.joined(separator: " · ") }
        }
        if now.timeIntervalSince(lastPublish) >= 0.1 { publish(at: now) }
    }

    func publish(at now: Date = Date()) {
        lastPublish = now
        if telemetry != pending { telemetry = pending }
    }
}
