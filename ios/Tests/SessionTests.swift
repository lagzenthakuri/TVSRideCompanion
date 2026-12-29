import SwiftUI
import XCTest
@testable import TVSRide

final class SessionTests: XCTestCase {
    private var defaults: UserDefaults!
    private let t0 = Date(timeIntervalSince1970: 1_800_000_000)

    override func setUp() {
        defaults = UserDefaults(suiteName: "SessionTests")
        defaults.removePersistentDomain(forName: "SessionTests")
    }

    // MARK: Rides

    func testRideIsTotalledAndSurvivesRelaunch() {
        let log = RideLog(defaults: defaults)
        log.start(now: t0)
        log.update(distanceKm: 2.5, now: t0 + 300)
        log.finish(now: t0 + 600)

        let reloaded = RideLog(defaults: defaults)
        XCTAssertEqual(reloaded.totalRides, 1)
        XCTAssertEqual(reloaded.totalKm, 2.5, accuracy: 0.001)
        XCTAssertEqual(reloaded.rides.first?.minutes(at: t0), 10)
    }

    func testDropoutIsNotARide() {
        let log = RideLog(defaults: defaults)
        log.start(now: t0)
        log.update(distanceKm: 0.04, now: t0 + 5)
        log.finish(now: t0 + 10)
        XCTAssertTrue(log.rides.isEmpty)
        XCTAssertEqual(log.totalRides, 0)
    }

    func testRideOpenWhenAppDiedIsClosedAtItsLastUpdate() {
        let log = RideLog(defaults: defaults)
        log.start(now: t0)
        log.update(distanceKm: 1.2, now: t0 + 120)

        let reloaded = RideLog(defaults: defaults)
        XCTAssertEqual(reloaded.rides.first?.endedAt, t0 + 120)
        XCTAssertEqual(reloaded.totalKm, 1.2, accuracy: 0.001)
    }

    func testExportIsJSONWithoutCoordinates() throws {
        let log = RideLog(defaults: defaults)
        log.start(now: t0)
        let spot = ParkingRecorder.Spot(at: t0, latitude: 12.34567, longitude: 76.54321)
        let json = DataExport.json(rides: log, parked: spot, theme: .auto)
        let root = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(json.utf8)) as? [String: Any])
        XCTAssertEqual(root["format"] as? String, "tvsride-export")
        XCTAssertEqual((root["rides"] as? [Any])?.count, 1)
        XCTAssertFalse(json.contains("12.34"))
    }

    // MARK: Alerts

    func testThermalRule() {
        var rule = ThermalRule()
        XCTAssertEqual(rule.onReading(0, now: t0), [])
        XCTAssertEqual(rule.onReading(40, now: t0), [])
        XCTAssertEqual(rule.onReading(60, now: t0 + 60), ["WARMED UP"])
        XCTAssertEqual(rule.onReading(100, now: t0 + 120), ["ENGINE HOT"])
        XCTAssertEqual(rule.onReading(98, now: t0 + 130), [])
        XCTAssertEqual(rule.onReading(101, now: t0 + 140), [], "98 is inside the hysteresis band")
        XCTAssertEqual(rule.onReading(97, now: t0 + 150), [])
        XCTAssertEqual(rule.onReading(100, now: t0 + 160), ["ENGINE HOT"])
    }

    func testLowFuelRule() {
        var rule = LowFuelRule()
        XCTAssertEqual([4, 1, 1, 2, 1, 3, 1].map { rule.next($0) }, [false, true, false, false, false, false, true])
        XCTAssertFalse(rule.next(nil))
        XCTAssertTrue(rule.next(1))
    }

    // MARK: Text

    func testFreshness() {
        XCTAssertEqual(Format.freshness(nil), "No telemetry received yet")
        XCTAssertEqual(Format.freshness(-1), "Telemetry live")
        XCTAssertEqual(Format.freshness(5), "Telemetry 5s old")
        XCTAssertEqual(Format.freshness(12), "Telemetry stale — 12s since last frame")
    }

    // MARK: Screens

    /// Renders every screen, light and dark, and attaches it to the test report.
    @MainActor
    func testScreensRender() throws {
        let link = ClusterLink()
        let screens: [(String, AnyView)] = [
            ("home", AnyView(HomeView(openOverview: {}, openScan: {}))),
            ("more", AnyView(MoreView(openScan: {}))),
            ("overview", AnyView(OverviewView())),
            ("log", AnyView(LogView(log: link.log))),
            ("scan", AnyView(ScanView())),
        ]
        let scene = try XCTUnwrap(UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first)
        for style in [UIUserInterfaceStyle.dark, .light] {
            for (name, screen) in screens {
                let window = UIWindow(windowScene: scene)
                window.overrideUserInterfaceStyle = style
                window.rootViewController = UIHostingController(rootView: screen
                    .environmentObject(link).environmentObject(link.live).environmentObject(link.prefs)
                    .environmentObject(link.rides).environmentObject(link.parking))
                window.makeKeyAndVisible()
                RunLoop.main.run(until: Date() + 0.5)
                let image = UIGraphicsImageRenderer(bounds: window.bounds).image { _ in
                    window.drawHierarchy(in: window.bounds, afterScreenUpdates: true)
                }
                let shot = XCTAttachment(image: image)
                shot.name = "\(name)-\(style == .dark ? "dark" : "light")"
                shot.lifetime = .keepAlways
                add(shot)
                window.isHidden = true
            }
        }
    }
}
