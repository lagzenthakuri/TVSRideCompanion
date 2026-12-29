import SwiftUI

struct DashboardView: View {
    @EnvironmentObject private var link: ClusterLink
    @State private var showingScan = false

    var body: some View {
        NavigationStack {
            // Re-evaluated every second so a silent link goes back to dashes.
            TimelineView(.periodic(from: .now, by: 1)) { context in
                let fresh = link.telemetry.isFresh(at: context.date)
                content(fresh ? link.telemetry : Telemetry(), waiting: link.phase == .connected && !fresh)
            }
            .navigationTitle("TVSRide")
            .sheet(isPresented: $showingScan) { ScanView() }
        }
    }

    private func content(_ t: Telemetry, waiting: Bool) -> some View {
        ScrollView {
            VStack(spacing: 16) {
                connectionCard(waiting: waiting)
                VStack(spacing: 0) {
                    Text(Format.int(t.speedKmh))
                        .font(.system(size: 96, weight: .regular, design: .rounded))
                        .monospacedDigit()
                    Text("km/h").foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
                .accessibilityElement(children: .combine)

                FuelGauge(bars: t.fuelBars)
                if t.milOn == true {
                    warning("Check engine" + (t.milBlinkCode.map { $0 > 0 ? " (code \($0))" : "" } ?? ""))
                }
                if t.serviceDue == true { warning("Service due") }

                LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 12) {
                    Tile("Odometer", Format.km(t.odometerKm), "km")
                    Tile("This connection", Format.km(t.connectedDistanceKm), "km")
                    Tile("Average speed", Format.int(t.averageSpeedKmh), "km/h")
                    Tile("Top speed", Format.int(t.topSpeedKmh), "km/h")
                    Tile("Engine speed", Format.int(t.engineRPM), "rpm")
                    Tile("Engine temp", Format.int(t.engineTempC), "°C")
                }
            }
            .padding()
        }
    }

    private func connectionCard(waiting: Bool) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Circle()
                    .fill(link.phase == .connected ? Color.green : Color.secondary)
                    .frame(width: 10, height: 10)
                    .accessibilityHidden(true)
                Text(status(waiting: waiting)).font(.headline)
                Spacer()
                if link.phase == .connecting { ProgressView() }
            }
            if let problem = link.problem {
                Text(problem).font(.subheadline).foregroundStyle(.red)
            }
            if link.bluetooth == .unauthorized, let url = URL(string: UIApplication.openSettingsURLString) {
                Link("Allow Bluetooth in Settings", destination: url)
            } else if link.bluetooth == .poweredOn {
                if link.phase != .idle {
                    Button(link.phase == .connected ? "Disconnect" : "Stop trying") { link.disconnect() }
                } else {
                    HStack {
                        if link.savedName != nil {
                            Button("Connect") { link.reconnectSaved() }.buttonStyle(.borderedProminent)
                        }
                        Button("Find scooter") { showingScan = true }.buttonStyle(.bordered)
                    }
                }
            }
        }
        .cardStyle()
    }

    private func status(waiting: Bool) -> String {
        switch link.bluetooth {
        case .poweredOff: return "Bluetooth is off"
        case .unauthorized: return "Bluetooth access is off"
        case .unsupported: return "Bluetooth isn't available"
        default: break
        }
        switch link.phase {
        case .idle: return "Disconnected"
        case .connecting: return "Looking for your scooter"
        case .connected: return waiting ? "Connected, waiting for data" : "Connected"
        }
    }

    private func warning(_ text: String) -> some View {
        Label(text, systemImage: "exclamationmark.triangle.fill")
            .foregroundStyle(.orange)
            .cardStyle()
    }
}

private struct Tile: View {
    let title: String
    let value: String
    let unit: String

    init(_ title: String, _ value: String, _ unit: String) {
        self.title = title
        self.value = value
        self.unit = unit
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).foregroundStyle(.secondary)
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value).font(.title2).monospacedDigit()
                Text(unit).font(.caption).foregroundStyle(.secondary)
            }
        }
        .cardStyle()
        .accessibilityElement(children: .combine)
    }
}

private struct FuelGauge: View {
    let bars: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Fuel").font(.caption).foregroundStyle(.secondary)
                Spacer()
                Text(bars.map { "\($0) of \(Telemetry.fuelBarMax)" } ?? "No usable reading").font(.caption)
            }
            HStack(spacing: 4) {
                ForEach(0..<Telemetry.fuelBarMax, id: \.self) { i in
                    RoundedRectangle(cornerRadius: 3)
                        .fill(i < (bars ?? 0) ? Color.accentColor : Color.secondary.opacity(0.2))
                        .frame(height: 12)
                }
            }
            .accessibilityHidden(true)
        }
        .cardStyle()
    }
}

enum Format {
    static func int(_ value: Int?) -> String { value.map(String.init) ?? "—" }
    static func km(_ value: Double?) -> String { value.map { String(format: "%.1f", $0) } ?? "—" }
}

extension View {
    func cardStyle() -> some View {
        frame(maxWidth: .infinity, alignment: .leading)
            .padding()
            .background(Color(.secondarySystemBackground), in: RoundedRectangle(cornerRadius: 16))
    }
}
