import SwiftUI

struct LogView: View {
    @ObservedObject var log: FrameLog

    var body: some View {
        NavigationStack {
            List(log.entries.reversed()) { entry in
                Text(entry.text).font(.caption2.monospaced()).textSelection(.enabled)
            }
            .listStyle(.plain)
            .overlay {
                if log.entries.isEmpty { Text("Nothing logged yet").foregroundStyle(.secondary) }
            }
            .navigationTitle("Log")
            .toolbar {
                ShareLink(item: log.text).disabled(log.entries.isEmpty)
            }
        }
    }
}
