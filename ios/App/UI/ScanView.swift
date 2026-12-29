import SwiftUI

struct ScanView: View {
    @EnvironmentObject private var link: ClusterLink
    @EnvironmentObject private var prefs: Prefs
    @Environment(\.dismiss) private var dismiss
    @State private var expanded: UUID?
    @State private var choices: [UUID: VehicleModel] = [:]

    private static let steps = [
        "Turn the ignition on",
        "Hold the MODE button on the switchgear for about 5 seconds",
        "The cluster screen should show “BT Pair” — that is the signal to scan",
        "The scooter appears as “TVS BT…” — pick it, then connect",
        "Still nothing? Disconnect the battery and reconnect it, which also forces pair mode",
    ]

    /// Likely clusters first.
    private var devices: [ClusterLink.Discovery] {
        link.discoveries.filter(\.looksLikeCluster)
            + (prefs.onlyClusters ? [] : link.discoveries.filter { !$0.looksLikeCluster })
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            ScrollView {
                VStack(spacing: 10) {
                    pairMode
                    SwitchRow(
                        title: "Only SmartXonnect clusters",
                        caption: "Turn off if your scooter never appears",
                        isOn: $prefs.onlyClusters
                    )
                    .card()
                    if devices.isEmpty { emptyNote }
                    ForEach(devices, content: row)
                    if !devices.isEmpty, !link.isScanning { scanAgain }
                }
                .padding(16)
            }
        }
        .pageBackground()
        .onAppear { link.startScan() }
        .onDisappear { link.stopScan() }
        .onChange(of: link.bluetooth) { if $0 == .poweredOn { link.startScan() } }
        .onChange(of: link.phase) { if $0 == .connected { dismiss() } }
    }

    private var header: some View {
        HStack(spacing: 12) {
            Button { dismiss() } label: {
                Image(systemName: "arrow.left").font(.title3).frame(width: 44, height: 44)
            }
            .accessibilityLabel("Back")
            VStack(alignment: .leading, spacing: 2) {
                Text("Find your scooter").font(.title2)
                Text(link.isScanning ? "Scanning — turn the ignition on" : "Scan stopped")
                    .font(.caption).foregroundStyle(Palette.muted)
            }
            Spacer()
            if link.isScanning { ProgressView() }
        }
        .foregroundStyle(Palette.text)
        .padding(.leading, 4)
        .padding(.trailing, 16)
        .padding(.top, 8)
    }

    private var pairMode: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("First time? Put the scooter in pair mode").font(.callout.weight(.semibold))
            ForEach(Self.steps, id: \.self) { Text("• \($0)").font(.caption) }
            Text("You only do this once. After pairing, the app connects on its own.")
                .font(.caption.weight(.semibold)).padding(.top, 4)
        }
        .card()
    }

    private var emptyNote: some View {
        VStack(spacing: 16) {
            BluetoothIcon(size: 44)
            Text(emptyText).font(.subheadline).foregroundStyle(Palette.muted).multilineTextAlignment(.center)
            if !link.isScanning, link.bluetooth == .poweredOn { scanAgain }
        }
        .padding(28)
    }

    private var emptyText: String {
        switch link.bluetooth {
        case .poweredOff: return "Bluetooth is off. Turn it on to scan."
        case .unauthorized: return "Bluetooth access is off. Allow it for TVSRide in Settings."
        case .unsupported: return "Bluetooth isn't available on this device."
        default:
            return link.isScanning
                ? "Looking for clusters…\n\nTurn the ignition on and keep the phone close."
                : "Nothing found.\n\nScan again with the ignition on."
        }
    }

    private var scanAgain: some View {
        Button("Scan again") { link.startScan() }.buttonStyle(PrimaryButton())
    }

    private func row(_ device: ClusterLink.Discovery) -> some View {
        let model = choices[device.id] ?? link.savedModel(for: device.id)
        return VStack(alignment: .leading, spacing: 12) {
            Button { expanded = expanded == device.id ? nil : device.id } label: {
                HStack(spacing: 12) {
                    BluetoothIcon(size: 24)
                    Text(device.name).font(.callout.weight(.semibold))
                    Spacer()
                    VStack(alignment: .trailing) {
                        Text("\(device.rssi) dBm")
                        Text(device.hasService ? "SmartXonnect"
                            : device.hasClusterName ? "likely cluster (name only)" : "not a cluster")
                            .foregroundStyle(Palette.muted)
                    }
                    .font(.caption)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if expanded == device.id {
                Text("Which model is this?").font(.subheadline.weight(.semibold))
                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 8) {
                    ForEach(VehicleModel.allCases, id: \.self) { choice in
                        Chip(title: choice.displayName, selected: choice == model) { choices[device.id] = choice }
                    }
                }
                Button {
                    link.connect(device, as: model)
                    dismiss()
                } label: {
                    Text("Connect as \(model.displayName)").frame(maxWidth: .infinity)
                }
                .buttonStyle(PrimaryButton())
            }
        }
        .card()
    }
}
