import CoreLocation
import SwiftUI

struct MoreView: View {
    let openScan: () -> Void

    @EnvironmentObject private var link: ClusterLink
    @EnvironmentObject private var prefs: Prefs
    @EnvironmentObject private var rides: RideLog
    @EnvironmentObject private var parking: ParkingRecorder
    @Environment(\.openURL) private var openURL
    @State private var name = ""
    @State private var showingAbout = false

    var body: some View {
        ScrollView {
            VStack(spacing: 12) {
                SectionLabel("Appearance")
                HStack(spacing: 8) {
                    ForEach(ThemeMode.allCases, id: \.self) { mode in
                        Chip(title: mode.label, selected: prefs.theme == mode) { prefs.theme = mode }
                    }
                }
                .card()
                greeting

                SectionLabel("Rides")
                ridesCard

                SectionLabel("Your data")
                VStack(alignment: .leading, spacing: 10) {
                    caption("Export rides, settings and when you last parked as JSON. "
                        + "Everything stays on your device unless you share it.")
                    ShareLink(item: DataExport.json(rides: rides, parked: parking.spot, theme: prefs.theme),
                              subject: Text("TVSRide export")) { Text("Export & share") }
                        .buttonStyle(OutlineButton())
                }
                .card()

                SectionLabel("Connection")
                connection

                SectionLabel("Permissions")
                permissions

                SectionLabel("Testing")
                SwitchRow(
                    title: "Keep screen on",
                    caption: "For testing only. The screen stays awake while this app is open, which uses more battery.",
                    isOn: $prefs.keepScreenOn
                )
                .card()
                homeCards

                SectionLabel("Not available on iPhone")
                VStack(alignment: .leading, spacing: 8) {
                    caption("iOS does not let an app read other apps' notifications or see who is calling, so the "
                        + "Android app's navigation mirroring, caller ID and message alerts cannot work here.")
                    caption("Ride Mode and the battery setting control Android's background service. On iPhone, "
                        + "“Reconnect automatically” above does that job.")
                }
                .card()

                VStack(alignment: .leading, spacing: 10) {
                    Text("How it works & privacy").font(.callout)
                    caption("What the app can and cannot do, and where your data stays.")
                    Button("Read") { showingAbout = true }.buttonStyle(OutlineButton())
                }
                .card()

                VStack(spacing: 4) {
                    Text("TVSRide").font(.callout.weight(.semibold))
                    caption("No account. No TVS server. Version \(Self.version)")
                }
                .frame(maxWidth: .infinity)
                .card()
            }
            .padding(16)
        }
        .scrollDismissesKeyboard(.interactively)
        .pageBackground()
        .onAppear { name = link.riderName }
        .alert("How it works & privacy", isPresented: $showingAbout) {
            Button("Close", role: .cancel) {}
        } message: {
            Text("""
            This app talks to your TVS instrument cluster directly over Bluetooth. There is no TVS account, no \
            cloud and no telemetry upload, and it makes no network requests.

            Your parked location, rides and rider name stay on this iPhone. Opening the parked spot hands it to \
            Apple Maps. Exports leave out coordinates and your name.

            An independent app, not made or endorsed by TVS Motor Company.
            """)
        }
    }

    private static let version =
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "?"

    private func caption(_ text: String) -> some View {
        Text(text).font(.caption).foregroundStyle(Palette.muted)
    }

    // MARK: - Cards

    private var greeting: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Console greeting").font(.callout.weight(.semibold))
            caption("Shown by the cluster on ignition. Saving sends it at once when connected, "
                + "otherwise on the next connection.")
            TextField("Rider name", text: $name)
                .submitLabel(.done)
                .onSubmit { save(name) }
                .onChange(of: name) { if $0.count > Outbound.textLimit { name = String($0.prefix(Outbound.textLimit)) } }
                .padding(12)
                .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Palette.outline))
            caption("\(name.count)/\(Outbound.textLimit)")
            HStack(spacing: 8) {
                Button("Save") { save(name) }.buttonStyle(PrimaryButton())
                Button("Clear") { save("") }.buttonStyle(OutlineButton())
            }
            let shown = Outbound.sanitize(link.riderName)
            Text(shown.isEmpty ? "Cluster shows HELLO RIDER" : "Saved. The cluster shows \(shown)").font(.caption)
        }
        .card()
    }

    private func save(_ new: String) {
        link.saveRiderName(new)
        name = link.riderName
    }

    private var ridesCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("\(rides.totalRides) rides · \(Format.tenths(rides.totalKm)) km total")
                .font(.subheadline.weight(.semibold))
            caption("Recorded on this phone from the cluster's odometer. No account, no cloud.")
            if rides.rides.isEmpty {
                Text("No rides yet. Connect to the scooter and ride.").font(.subheadline)
            } else {
                Divider()
                ForEach(rides.rides.prefix(5), id: \.startedAt) { ride in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(ride.startedAt.formatted(.dateTime.day().month().hour().minute()))
                                .font(.subheadline.weight(.semibold))
                            caption((ride.endedAt == nil ? "In progress · " : "") + "\(ride.minutes(at: Date())) min")
                        }
                        Spacer()
                        Text("\(Format.tenths(ride.distanceKm)) km").font(.subheadline)
                    }
                }
            }
        }
        .card()
    }

    private var connection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(link.model.displayName).font(.callout.weight(.semibold))
            Text("State: \(link.statusLabel)")
            if let saved = link.savedName { Text("Scooter: \(saved)") }
            HStack(spacing: 8) {
                Button(action: openScan) { Text("Scan").frame(maxWidth: .infinity) }
                    .buttonStyle(PrimaryButton())
                Button { link.disconnect() } label: { Text("Disconnect").frame(maxWidth: .infinity) }
                    .buttonStyle(OutlineButton())
                    .disabled(link.phase == .idle)
            }
            if link.savedName != nil {
                Button("Forget this scooter", role: .destructive) { link.forget() }.font(.subheadline)
            }
            Divider()
            SwitchRow(
                title: "Reconnect automatically",
                caption: "Connects when the saved scooter comes into range. Works in the background "
                    + "unless you swipe the app closed.",
                isOn: $prefs.autoConnect
            )
        }
        .card()
    }

    private var permissions: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Bluetooth: " + (link.bluetooth == .unauthorized ? "off, required to connect" : "allowed"))
            switch parking.authorization {
            case .authorizedAlways, .authorizedWhenInUse:
                Text("Location: allowed, saves your parked spot")
            case .notDetermined:
                Text("Location: needed to save your parked spot")
                Button("Allow location") { parking.requestPermission() }.buttonStyle(OutlineButton())
            default:
                Text("Location: off, so your parked spot is not saved")
            }
            if link.bluetooth == .unauthorized || parking.authorization == .denied {
                Button("Open Settings") {
                    if let url = URL(string: UIApplication.openSettingsURLString) { openURL(url) }
                }
                .buttonStyle(OutlineButton())
            }
        }
        .font(.subheadline)
        .card()
    }

    private var homeCards: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Home screen cards").font(.callout)
            caption("Choose which cards appear on Home.")
            ForEach(HomeCard.allCases, id: \.self) { card in
                SwitchRow(title: card.label, isOn: Binding(
                    get: { prefs.shows(card) },
                    set: { prefs.set(card, visible: $0) }
                ))
            }
        }
        .card()
    }
}
