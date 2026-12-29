// Ported from ThermalSession.kt and LowFuelRule.kt. Shown in the app only;
// nothing here is written to the cluster.

import Foundation

struct ThermalRule {
    static let warmUpC = 60
    static let hotC = 100
    private static let hysteresisC = 3
    private static let gap: TimeInterval = 3 * 60
    private static let hotRepeat: TimeInterval = 5 * 60

    private var lastReadingAt: Date?
    private var startedCold = false
    private var warmedUp = false
    private var lastHotAlert: Date?

    /// Labels raised by this reading. Zero means the cluster has no reading.
    mutating func onReading(_ tempC: Int, now: Date) -> [String] {
        guard tempC > 0 else { return [] }
        if lastReadingAt.map({ now.timeIntervalSince($0) > Self.gap }) ?? true {
            self = ThermalRule()
            startedCold = tempC < Self.warmUpC
        }
        lastReadingAt = now

        var events: [String] = []
        if startedCold, !warmedUp, tempC >= Self.warmUpC {
            warmedUp = true
            events.append("WARMED UP")
        }
        if tempC >= Self.hotC {
            if lastHotAlert.map({ now.timeIntervalSince($0) >= Self.hotRepeat }) ?? true {
                events.append("ENGINE HOT")
                lastHotAlert = now
            }
        } else if tempC <= Self.hotC - Self.hysteresisC {
            lastHotAlert = nil
        }
        return events
    }
}

/// Fires once on dropping to one bar, and re-arms at three bars or when the
/// reading goes missing.
struct LowFuelRule {
    private var armed = true

    mutating func next(_ bars: Int?) -> Bool {
        guard let bars, bars < 3 else {
            armed = true
            return false
        }
        guard bars == 1, armed else { return false }
        armed = false
        return true
    }
}
