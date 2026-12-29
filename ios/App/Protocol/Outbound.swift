// Phone-to-cluster frames. Only the keepalive and the rider name are built:
// calibration ids alter cluster behaviour and must never be sent from here.

import Foundation

enum Outbound {
    static let size = 20
    static let textLimit = 17

    /// `5B 4A`. The cluster drops the link when this stops, and it sets the
    /// cluster clock, so the time fields must be real. Byte 18 is zero: the
    /// official builder writes no checksum.
    static func keepalive(
        now: Date,
        timeZone: TimeZone = .current,
        signalBars: Int,
        batteryBars: Int
    ) -> [UInt8] {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        let c = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: now)
        let hour = c.hour ?? 0

        var b = [UInt8](repeating: 0, count: size)
        b[0] = 0x5B
        b[1] = 0x4A
        b[2] = UInt8(min(max(signalBars, 0), 9) << 4 | min(max(batteryBars, 0), 9))
        b[5] = 2
        b[6] = UInt8(hour % 12 == 0 ? 12 : hour % 12) // 12-hour, midnight is 12
        b[7] = UInt8(c.minute ?? 0)
        b[8] = UInt8(min(c.second ?? 0, 59))
        b[9] = hour < 12 ? 0 : 1
        b[12] = UInt8(c.day ?? 1)
        b[13] = UInt8(c.month ?? 1)
        b[14] = UInt8((c.year ?? 2000) % 100)
        b[19] = 0xFF
        return b
    }

    /// `5B 52`, the greeting shown at ignition.
    static func riderName(_ name: String) -> [UInt8] {
        var b = [UInt8](repeating: 0, count: size)
        b[0] = 0x5B
        b[1] = 0x52
        for (i, byte) in sanitize(name).utf8.enumerated() {
            b[2 + i] = byte
        }
        b[19] = 0xFF
        return b
    }

    /// ASCII the cluster can draw. Accents fold to plain letters, emoji become
    /// `X`, and any other character becomes a single space.
    static func sanitize(_ text: String) -> String {
        var out = ""
        var lastWasSpace = false
        for scalar in text.decomposedStringWithCanonicalMapping.unicodeScalars {
            if scalar.properties.generalCategory == .nonspacingMark { continue }
            if isAllowed(scalar) {
                out.unicodeScalars.append(scalar)
                lastWasSpace = false
            } else if isSymbol(scalar) {
                out.append("X")
                lastWasSpace = false
            } else if !lastWasSpace {
                out.append(" ")
                lastWasSpace = true
            }
        }
        return String(out.prefix(textLimit)).trimmingCharacters(in: .whitespaces)
    }

    private static func isAllowed(_ s: Unicode.Scalar) -> Bool {
        switch s {
        case "A"..."Z", "a"..."z", "0"..."9", "+", "-", "<", ">", "^": return true
        default: return false
        }
    }

    private static func isSymbol(_ s: Unicode.Scalar) -> Bool {
        switch s.value {
        case 0x1F300...0x1F6FF, 0x1F900...0x1F9FF, 0x1FA70...0x1FAFF, 0x2600...0x26FF, 0x200D:
            return true
        default:
            let category = s.properties.generalCategory
            return category == .otherSymbol || category == .unassigned
        }
    }
}
