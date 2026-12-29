// Inbound frame decoding for the Ntorq protocol family (Ntorq and Raider).
//
// Ported from app/src/main/java/dev/tvsopen/protocol/NtorqDriver.kt, which holds
// the provenance of every offset. Values stay raw here; Telemetry scales them,
// once. Doing both is what made the Android odometer read 10x low.

import Foundation

enum Field {
    case speed, odometer, fuelLevel, averageSpeed, topSpeed, engineRPM
    case serviceReminder, milBlinkCode, vehicleDiagnostics
    case engineTemperature, batteryVoltage
    case timeTo60, softwareVersion
    case averageEconomy, instantEconomy, distanceToEmpty
}

struct FieldSpec {
    let field: Field
    /// 0-based byte index.
    let offset: Int
    var length = 1

    /// Multi-byte fields are big-endian, confirmed on hardware.
    func read(_ bytes: [UInt8]) -> Int? {
        guard offset >= 0, length > 0, offset + length <= bytes.count else { return nil }
        return bytes[offset..<(offset + length)].reduce(0) { ($0 << 8) | Int($1) }
    }
}

struct DecodedFrame {
    let dataID: UInt8
    let values: [Field: Int]
}

enum FrameDecoder {
    static let frameSize = 20
    private static let validLeads: Set<UInt8> = [0x5A, 0x5B, 0x9B]

    private static let layouts: [UInt8: [FieldSpec]] = [
        0x10: [
            FieldSpec(field: .speed, offset: 2),
            FieldSpec(field: .odometer, offset: 3, length: 3),
            FieldSpec(field: .fuelLevel, offset: 6),
            FieldSpec(field: .averageSpeed, offset: 7),
            FieldSpec(field: .topSpeed, offset: 9),
            FieldSpec(field: .timeTo60, offset: 13),
            FieldSpec(field: .engineRPM, offset: 17, length: 2),
        ],
        0x11: [
            FieldSpec(field: .serviceReminder, offset: 4),
            FieldSpec(field: .softwareVersion, offset: 7),
            FieldSpec(field: .milBlinkCode, offset: 8),
            FieldSpec(field: .vehicleDiagnostics, offset: 10),
        ],
        0x18: [
            FieldSpec(field: .engineTemperature, offset: 8),
            FieldSpec(field: .batteryVoltage, offset: 11),
        ],
        0x19: [
            FieldSpec(field: .averageEconomy, offset: 8),
            FieldSpec(field: .instantEconomy, offset: 9),
            FieldSpec(field: .distanceToEmpty, offset: 11, length: 2),
        ],
    ]

    /// Nil for anything malformed. A well-framed but unknown data id decodes to
    /// no values, so it counts as link activity without inventing telemetry.
    static func decode(_ bytes: [UInt8]) -> DecodedFrame? {
        guard bytes.count >= frameSize, validLeads.contains(bytes[0]) else { return nil }
        var values: [Field: Int] = [:]
        for spec in layouts[bytes[1]] ?? [] {
            values[spec.field] = spec.read(bytes)
        }
        return DecodedFrame(dataID: bytes[1], values: values)
    }

    /// The handshake challenge. No Ntorq has been seen sending one, so this app
    /// does not answer it; it is recognised only so the log can say so.
    static func isChallenge(_ bytes: [UInt8]) -> Bool {
        bytes.count >= 2 && (bytes[0] == 0x9A || bytes[0] == 0x9B) && bytes[1] == 0xF2
    }
}
