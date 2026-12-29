import SwiftUI

struct OverviewView: View {
    @EnvironmentObject private var live: LiveData

    var body: some View {
        let t = live.telemetry
        ScrollView {
            VStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Vehicle Overview").font(.largeTitle).foregroundStyle(Palette.text)
                    TimelineView(.periodic(from: .now, by: 1)) { context in
                        Text(t.lastFrameAt != nil && !t.isFresh(at: context.date)
                            ? "Last values received" : "Live from the instrument cluster")
                            .font(.subheadline).foregroundStyle(Palette.muted)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.top, 18)

                HStack(spacing: 12) {
                    BigStat("Top Speed", Format.int(t.topSpeedKmh), "km/h", icon: "speedometer")
                    BigStat("Engine RPM", Format.int(t.engineRPM), "rpm", icon: "bolt.fill")
                }
                BigStat("Best 0–60", Format.tenths(t.timeTo60Sec), "sec", icon: "timer")

                SectionLabel("Fuel")
                FuelGauge(bars: t.fuelBars)
                let notices = [live.thermalAlert, live.lowFuelAlert].compactMap { $0 }
                if !notices.isEmpty {
                    Text(notices.joined(separator: " · "))
                        .font(.caption.weight(.semibold)).foregroundStyle(Palette.warning)
                }

                SectionLabel("Distance Travelled")
                HStack(spacing: 12) {
                    SmallStat("Total distance", Format.tenths(t.odometerKm), icon: "road.lanes")
                    SmallStat("This connection", Format.tenths(t.connectedDistanceKm), icon: "road.lanes")
                }

                SectionLabel("Cluster telemetry")
                HStack(spacing: 12) {
                    SmallStat("Battery (V)", Format.tenths(t.batteryVolts), icon: "battery.100.bolt")
                    SmallStat("Coolant (°C)", Format.int(t.engineTempC), icon: "thermometer")
                }
                HStack(spacing: 12) {
                    SmallStat("Range (km)", Format.int(t.distanceToEmptyKm), icon: "fuelpump.fill")
                    SmallStat("Service", t.serviceDue.map { $0 ? "Due" : "OK" } ?? Format.missing, icon: "wrench.fill")
                }
                HStack(spacing: 12) {
                    SmallStat("Check engine", checkEngine(t), icon: "exclamationmark.triangle.fill")
                    SmallStat("Avg economy", economy(t.averageEconomyKmpl), icon: "speedometer")
                }
                HStack(spacing: 12) {
                    SmallStat("Instant economy", economy(t.instantEconomyKmpl), icon: "speedometer")
                    SmallStat("Firmware", t.softwareVersion ?? Format.missing, icon: "wrench.fill")
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 28)
        }
        .pageBackground()
    }

    private func economy(_ value: Int?) -> String { value.map { "\($0) kmpl" } ?? Format.missing }

    private func checkEngine(_ t: Telemetry) -> String {
        guard let on = t.milOn else { return Format.missing }
        guard on else { return "Off" }
        return t.milBlinkCode.map { $0 > 0 ? "On (\($0))" : "On" } ?? "On"
    }
}

private struct BigStat: View {
    let label: String, value: String, unit: String, icon: String

    init(_ label: String, _ value: String, _ unit: String, icon: String) {
        self.label = label
        self.value = value
        self.unit = unit
        self.icon = icon
    }

    var body: some View {
        VStack(spacing: 0) {
            TileIcon(name: icon)
            Spacer()
            HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text(value).font(.system(.title, design: .monospaced).weight(.medium))
                    .lineLimit(1).minimumScaleFactor(0.6)
                Text(unit).font(.caption)
            }
            Text(label).font(.subheadline)
        }
        .padding(16)
        .frame(maxWidth: .infinity, minHeight: 140)
        .tile()
        .accessibilityElement(children: .combine)
    }
}

private struct SmallStat: View {
    let label: String, value: String, icon: String

    init(_ label: String, _ value: String, icon: String) {
        self.label = label
        self.value = value
        self.icon = icon
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            TileIcon(name: icon).padding(.bottom, 12)
            Text(value).font(.system(.title2, design: .monospaced).weight(.medium))
                .lineLimit(1).minimumScaleFactor(0.6)
            Text(label).font(.caption).foregroundStyle(Palette.muted)
        }
        .card()
        .accessibilityElement(children: .combine)
    }
}

private struct FuelGauge: View {
    let bars: Int?

    var body: some View {
        VStack(spacing: 10) {
            HStack(spacing: 10) {
                Text("E")
                HStack(spacing: 4) {
                    ForEach(0..<Telemetry.fuelBarMax, id: \.self) { i in
                        RoundedRectangle(cornerRadius: 4)
                            .fill(i < (bars ?? 0) ? Palette.primary : Palette.outline.opacity(0.35))
                            .frame(height: 22)
                    }
                }
                Text("F")
            }
            .font(.subheadline.weight(.semibold))
            .accessibilityHidden(true)
            Text(bars.map { "\($0) of \(Telemetry.fuelBarMax) bars" } ?? "No usable reading").font(.caption)
        }
        .foregroundStyle(Palette.muted)
        .card()
    }
}
