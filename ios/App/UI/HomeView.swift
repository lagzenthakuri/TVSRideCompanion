import SwiftUI

struct HomeView: View {
    let openOverview: () -> Void
    let openScan: () -> Void

    @EnvironmentObject private var link: ClusterLink
    @EnvironmentObject private var prefs: Prefs
    @EnvironmentObject private var parking: ParkingRecorder
    @Environment(\.openURL) private var openURL

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                header
                if let problem = link.problem {
                    Text(problem).font(.subheadline).foregroundStyle(Palette.error).card()
                }
                if prefs.shows(.shortcuts) {
                    SectionLabel("Your scooter")
                    HStack(spacing: 12) {
                        shortcut("Overview", icon: "speedometer", action: openOverview)
                        shortcut("Last parked", icon: "mappin.and.ellipse", action: openParked)
                            .disabled(parking.spot == nil)
                    }
                }
                if prefs.shows(.connect) { connectCard }
                if prefs.shows(.parked) {
                    SectionLabel("While riding")
                    parkedCard
                }
                if prefs.shows(.link) {
                    SectionLabel("Link")
                    LinkCard()
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 28)
        }
        .pageBackground()
    }

    private var connected: Bool { link.phase == .connected }

    private var header: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 2) {
                Text("TVSRide").font(.largeTitle).foregroundStyle(Palette.text)
                Text(link.model.displayName).font(.subheadline).foregroundStyle(Palette.muted)
            }
            Spacer()
            HStack(spacing: 6) {
                BluetoothIcon(size: 16)
                Text(link.statusLabel).font(.subheadline.weight(.medium)).lineLimit(1)
            }
            .foregroundStyle(Palette.text)
            .padding(.horizontal, 12)
            .padding(.vertical, 7)
            .background(Palette.tile, in: Capsule())
            .overlay(Capsule().strokeBorder(Palette.outline))
            Circle()
                .fill(connected ? Palette.connected : Palette.outline)
                .frame(width: 36, height: 36)
                .accessibilityHidden(true)
        }
        .padding(.top, 18)
    }

    private func shortcut(_ title: String, icon: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 8) {
                TileIcon(name: icon)
                Text(title).font(.subheadline)
            }
            .frame(maxWidth: .infinity, minHeight: 104)
            .tile()
        }
        .buttonStyle(.plain)
    }

    private var connectCard: some View {
        Button(action: openScan) {
            HStack(spacing: 14) {
                BluetoothIcon()
                VStack(alignment: .leading, spacing: 2) {
                    Text(connected ? "Connected" : "Connect").font(.callout.weight(.semibold))
                    Text(connected ? "Using Bluetooth" : link.statusLabel)
                        .font(.footnote).foregroundStyle(Palette.muted)
                }
            }
            .card()
        }
        .buttonStyle(.plain)
    }

    private var parkedCard: some View {
        Button(action: openParked) {
            HStack(spacing: 14) {
                TileIcon(name: "mappin.and.ellipse")
                VStack(alignment: .leading, spacing: 2) {
                    Text("Last Parked").font(.callout.weight(.semibold))
                    Text(parking.spot?.label ?? "Not recorded on this device").font(.footnote)
                }
                Spacer()
                TimelineView(.everyMinute) { context in
                    Text(parking.spot.map { "\(Format.ago(context.date.timeIntervalSince($0.at))) ago" }
                        ?? Format.missing)
                        .font(.caption).foregroundStyle(Palette.muted)
                }
            }
            .card()
        }
        .buttonStyle(.plain)
        .allowsHitTesting(parking.spot != nil)
    }

    private func openParked() {
        if let url = parking.spot?.mapsURL { openURL(url) }
    }
}

/// How old the last frame is: the one sign that the link is really alive.
private struct LinkCard: View {
    @EnvironmentObject private var live: LiveData

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            Text(Format.freshness(live.telemetry.lastFrameAt.map { context.date.timeIntervalSince($0) }))
                .foregroundStyle(Palette.muted)
                .card()
        }
    }
}
