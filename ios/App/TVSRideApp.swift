import SwiftUI

@main
struct TVSRideApp: App {
    @StateObject private var link = ClusterLink()

    var body: some Scene {
        WindowGroup {
            TabView {
                DashboardView()
                    .tabItem { Label("Ride", systemImage: "gauge") }
                SettingsView()
                    .tabItem { Label("Settings", systemImage: "gearshape") }
                LogView(log: link.log)
                    .tabItem { Label("Log", systemImage: "list.bullet.rectangle") }
            }
            .environmentObject(link)
            .onAppear { link.start() }
        }
    }
}
