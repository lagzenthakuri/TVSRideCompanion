import SwiftUI

struct LogView: View {
    @ObservedObject var log: FrameLog
    @State private var minLevel = FrameLog.Level.info
    @State private var follow = true

    var body: some View {
        let shown = log.entries.filter { $0.level.rawValue >= minLevel.rawValue }
        VStack(spacing: 0) {
            controls(shown: shown.count)
            Divider()
            if shown.isEmpty {
                Text("No records yet. Connect to a scooter, or check the filter level.")
                    .font(.subheadline).foregroundStyle(Palette.muted)
                    .padding(24)
                    .frame(maxHeight: .infinity)
            } else {
                list(shown)
            }
        }
        .frame(maxWidth: .infinity)
        .pageBackground()
    }

    private func controls(shown: Int) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("\(log.frameCount) frames · \(shown) shown"
                + (minLevel == .debug ? "" : " · tap DEBUG for raw frames"))
                .font(.subheadline.weight(.semibold))
            HStack(spacing: 6) {
                ForEach(FrameLog.Level.allCases, id: \.self) { level in
                    Chip(title: level.name, selected: minLevel == level) { minLevel = level }
                }
            }
            HStack(spacing: 20) {
                Button(follow ? "Follow: on" : "Follow: off") { follow.toggle() }
                Button("Clear") { log.clear() }
                ShareLink(item: log.text) { Text("Export…") }
                    .buttonStyle(OutlineButton())
                    .disabled(log.entries.isEmpty)
            }
            .font(.subheadline.weight(.semibold))
            .tint(Palette.primary)
        }
        .foregroundStyle(Palette.text)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(Palette.tile)
    }

    private func list(_ shown: [FrameLog.Entry]) -> some View {
        ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 4) {
                    ForEach(shown) { entry in
                        Text(entry.text)
                            .font(.system(.caption2, design: .monospaced))
                            .foregroundStyle(color(entry.level))
                            .textSelection(.enabled)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
            }
            .onAppear { scroll(proxy, to: shown.last?.id) }
            .onChange(of: shown.last?.id) { scroll(proxy, to: $0) }
            .onChange(of: follow) { _ in scroll(proxy, to: shown.last?.id) }
        }
    }

    private func scroll(_ proxy: ScrollViewProxy, to id: Int?) {
        if follow, let id { proxy.scrollTo(id, anchor: .bottom) }
    }

    private func color(_ level: FrameLog.Level) -> Color {
        switch level {
        case .debug: return Palette.text
        case .info: return Palette.primary
        case .warn: return Palette.warning
        case .error: return Palette.error
        }
    }
}
