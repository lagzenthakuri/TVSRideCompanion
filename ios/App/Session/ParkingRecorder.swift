import CoreLocation

/// Remembers where the scooter was when the link dropped. Stored on this phone
/// only; coordinates are never written to the log.
final class ParkingRecorder: NSObject, ObservableObject {
    struct Spot: Codable, Equatable {
        let at: Date
        let latitude: Double
        let longitude: Double

        var label: String {
            String(format: "%.5f, %.5f", locale: Locale(identifier: "en_US_POSIX"), latitude, longitude)
        }

        var mapsURL: URL? {
            let ll = label.replacingOccurrences(of: " ", with: "")
            return URL(string: "maps://?ll=\(ll)&q=Parked%20scooter")
        }
    }

    private static let key = "parkedSpot"

    @Published private(set) var spot: Spot?
    @Published private(set) var authorization: CLAuthorizationStatus

    private let manager = CLLocationManager()
    private let log: FrameLog
    private var riding = false
    private var latest: CLLocation?

    init(log: FrameLog) {
        self.log = log
        authorization = manager.authorizationStatus
        spot = UserDefaults.standard.data(forKey: Self.key)
            .flatMap { try? JSONDecoder().decode(Spot.self, from: $0) }
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyNearestTenMeters
        manager.distanceFilter = 10
        // A pause at a long stop would not resume while the phone is locked.
        manager.pausesLocationUpdatesAutomatically = false
    }

    func requestPermission() { manager.requestWhenInUseAuthorization() }

    func rideStarted() {
        riding = true
        latest = nil
        if authorization == .notDetermined { requestPermission() }
        resume()
    }

    /// iOS only lets location start with the app on screen, so this is called
    /// again when it comes forward. Once started it runs until the ride ends.
    func resume() {
        guard riding, isAllowed else { return }
        manager.allowsBackgroundLocationUpdates = true
        manager.startUpdatingLocation()
    }

    func rideEnded() {
        guard riding else { return }
        riding = false
        manager.stopUpdatingLocation()
        guard let latest else {
            log.info("Parked spot not recorded: no location fix")
            return
        }
        let new = Spot(at: Date(), latitude: latest.coordinate.latitude, longitude: latest.coordinate.longitude)
        spot = new
        UserDefaults.standard.set(try? JSONEncoder().encode(new), forKey: Self.key)
        log.info("Parked spot saved")
    }

    private var isAllowed: Bool {
        authorization == .authorizedWhenInUse || authorization == .authorizedAlways
    }
}

extension ParkingRecorder: CLLocationManagerDelegate {
    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        authorization = manager.authorizationStatus
        if isAllowed { resume() } else { latest = nil }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        if riding, let fix = locations.last, fix.horizontalAccuracy >= 0 { latest = fix }
    }

    func locationManager(_ manager: CLLocationManager, didFailWithError error: Error) {
        log.warn("Location unavailable: \(error.localizedDescription)")
    }
}
