// Colours and shared pieces, matched to app/.../ui/theme/Theme.kt.

import SwiftUI

enum Palette {
    static let primary = Color(hex: 0x0052FF)
    static let connected = Color(hex: 0x05B169)
    static let error = Color(hex: 0xCF202F)
    static let background = adaptive(0xFFFFFF, 0x0A0B0D)
    static let tile = adaptive(0xF7F7F7, 0x16181C)
    static let outline = adaptive(0xDEE1E6, 0x5B616E)
    static let text = adaptive(0x0A0B0D, 0xFFFFFF)
    static let muted = adaptive(0x5B616E, 0xA8ACB3)
    static let warning = adaptive(0x003ECC, 0xA8B8CC)

    private static func adaptive(_ light: UInt32, _ dark: UInt32) -> Color {
        Color(UIColor { UIColor(Color(hex: $0.userInterfaceStyle == .dark ? dark : light)) })
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(
            red: Double(hex >> 16 & 0xFF) / 255,
            green: Double(hex >> 8 & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}

enum Format {
    static let missing = "—"
    static func int(_ value: Int?) -> String { value.map(String.init) ?? missing }
    static func tenths(_ value: Double?) -> String { value.map { String(format: "%.1f", $0) } ?? missing }

    static func ago(_ interval: TimeInterval) -> String {
        let minutes = max(0, Int(interval / 60))
        if minutes < 60 { return "\(minutes)m" }
        return minutes < 60 * 24 ? "\(minutes / 60)h" : "\(minutes / (60 * 24))d"
    }

    static func freshness(_ age: TimeInterval?) -> String {
        guard let age else { return "No telemetry received yet" }
        if age < 3 { return "Telemetry live" }
        if age < Telemetry.staleAfter { return "Telemetry \(Int(age))s old" }
        return "Telemetry stale — \(Int(age))s since last frame"
    }
}

extension View {
    func tile() -> some View {
        foregroundStyle(Palette.text)
            .background(Palette.tile, in: RoundedRectangle(cornerRadius: 24))
            .overlay(RoundedRectangle(cornerRadius: 24).strokeBorder(Palette.outline))
    }

    /// A full-width tile with the standard padding.
    func card() -> some View {
        frame(maxWidth: .infinity, alignment: .leading).padding(16).tile()
    }

    func pageBackground() -> some View {
        background(Palette.background.ignoresSafeArea())
    }
}

struct SectionLabel: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text.uppercased())
            .font(.caption.weight(.semibold))
            .foregroundStyle(Palette.muted)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.top, 8)
            .accessibilityAddTraits(.isHeader)
    }
}

/// SF Symbols has no Bluetooth glyph.
struct BluetoothIcon: View {
    var size: CGFloat = 26

    var body: some View {
        Path { p in
            let points: [(CGFloat, CGFloat)] = [
                (0.27, 0.3), (0.73, 0.7), (0.5, 0.92), (0.5, 0.08), (0.73, 0.3), (0.27, 0.7),
            ]
            p.addLines(points.map { CGPoint(x: $0.0 * size, y: $0.1 * size) })
        }
        .stroke(Palette.primary, style: StrokeStyle(lineWidth: size / 12, lineCap: .round, lineJoin: .round))
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

struct TileIcon: View {
    let name: String
    var body: some View {
        Image(systemName: name)
            .font(.system(size: 22))
            .foregroundStyle(Palette.muted)
            .frame(width: 26, height: 26)
            .accessibilityHidden(true)
    }
}

struct PrimaryButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .background(Palette.primary, in: Capsule())
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

struct OutlineButton: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.subheadline.weight(.semibold))
            .foregroundStyle(Palette.primary)
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .overlay(Capsule().strokeBorder(Palette.outline))
            .contentShape(Capsule())
            .opacity(configuration.isPressed ? 0.6 : 1)
    }
}

struct Chip: View {
    let title: String
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.footnote.weight(selected ? .semibold : .regular))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(maxWidth: .infinity)
                .padding(.vertical, 9)
                .padding(.horizontal, 6)
                .foregroundStyle(selected ? Color.white : Palette.text)
                .background(selected ? Palette.primary : .clear, in: RoundedRectangle(cornerRadius: 8))
                .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(selected ? .clear : Palette.outline))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// A title and caption beside a switch.
struct SwitchRow: View {
    let title: String
    var caption: String?
    @Binding var isOn: Bool

    var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.callout)
                if let caption {
                    Text(caption).font(.caption).foregroundStyle(Palette.muted)
                }
            }
        }
        .tint(Palette.primary)
    }
}
