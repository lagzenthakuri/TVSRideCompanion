import SwiftUI

@main
struct TVSRideApp: App {
    @StateObject private var link = ClusterLink()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(link)
                .environmentObject(link.live)
                .environmentObject(link.prefs)
                .environmentObject(link.rides)
                .environmentObject(link.parking)
        }
    }
}

struct RootView: View {
    enum Tab { case home, more, overview, log }

    @EnvironmentObject private var link: ClusterLink
    @EnvironmentObject private var prefs: Prefs
    @Environment(\.scenePhase) private var scenePhase
    @State private var tab = Tab.home
    @State private var scanning = false

    var body: some View {
        // Same order as the Android navigation bar.
        TabView(selection: $tab) {
            HomeView(openOverview: { tab = .overview }, openScan: { scanning = true })
                .tabItem { Label("Home", systemImage: "house.fill") }
                .tag(Tab.home)
            MoreView(openScan: { scanning = true })
                .tabItem { Label("More", systemImage: "ellipsis") }
                .tag(Tab.more)
            OverviewView()
                .tabItem { Label("Overview", systemImage: "speedometer") }
                .tag(Tab.overview)
            LogView(log: link.log)
                .tabItem { Label("Log", systemImage: "doc.text.fill") }
                .tag(Tab.log)
        }
        .fullScreenCover(isPresented: $scanning) {
            ScanView().preferredColorScheme(prefs.theme.colorScheme)
        }
        .preferredColorScheme(prefs.theme.colorScheme)
        .onAppear {
            link.start()
            UIApplication.shared.isIdleTimerDisabled = prefs.keepScreenOn
        }
        .onChange(of: prefs.keepScreenOn) { UIApplication.shared.isIdleTimerDisabled = $0 }
        .onChange(of: scenePhase) { if $0 == .active { link.parking.resume() } }
    }
}
