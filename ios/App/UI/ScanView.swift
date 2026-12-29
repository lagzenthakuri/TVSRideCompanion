import SwiftUI

struct ScanView: View {
    @EnvironmentObject private var link: ClusterLink
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section("Likely scooters") {
                    let clusters = link.discoveries.filter(\.looksLikeCluster)
                    if clusters.isEmpty {
                        Text(link.isScanning ? "Searching…" : "None found. Turn the ignition on and scan again.")
                            .foregroundStyle(.secondary)
                    }
                    ForEach(clusters, content: row)
                }
                let others = link.discoveries.filter { !$0.looksLikeCluster }
                if !others.isEmpty {
                    Section("Other Bluetooth devices") {
                        ForEach(others, content: row)
                    }
                }
            }
            .navigationTitle("Find scooter")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .primaryAction) {
                    if link.isScanning {
                        ProgressView()
                    } else {
                        Button("Scan again") { link.startScan() }
                    }
                }
            }
            .onAppear { link.startScan() }
            .onDisappear { link.stopScan() }
        }
    }

    private func row(_ discovery: ClusterLink.Discovery) -> some View {
        Button(discovery.name) {
            link.connect(discovery)
            dismiss()
        }
    }
}
