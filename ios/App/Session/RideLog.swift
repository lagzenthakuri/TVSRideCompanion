import Foundation

/// One connected period. Distance is the odometer delta.
struct Ride: Codable, Equatable {
    let startedAt: Date
    var endedAt: Date?
    var distanceKm = 0.0
    /// When the distance last changed: the best end time for a ride that was
    /// open when iOS killed the app.
    var updatedAt: Date

    func minutes(at now: Date) -> Int {
        max(0, Int((endedAt ?? now).timeIntervalSince(startedAt) / 60))
    }
}

/// Local ride history: the latest rides, plus totals that outlive that window.
final class RideLog: ObservableObject {
    private struct Stored: Codable {
        var rides: [Ride] = []
        var totalRides = 0
        var totalKm = 0.0
    }

    static let maxRides = 100
    /// Shorter than this is a Bluetooth dropout, not a ride.
    static let minRideKm = 0.1
    private static let key = "rideLog"

    @Published private var stored: Stored
    private let defaults: UserDefaults

    /// Most recent first.
    var rides: [Ride] { stored.rides }
    var totalRides: Int { stored.totalRides }
    var totalKm: Double { stored.totalKm }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        stored = defaults.data(forKey: Self.key)
            .flatMap { try? JSONDecoder().decode(Stored.self, from: $0) } ?? Stored()
        closeOrphan()
    }

    func start(now: Date = Date()) {
        closeOrphan()
        stored.rides.insert(Ride(startedAt: now, updatedAt: now), at: 0)
        stored.rides = Array(stored.rides.prefix(Self.maxRides))
        persist()
    }

    /// Writes only when the displayed tenth of a kilometre changes.
    func update(distanceKm: Double, now: Date = Date()) {
        guard let open = stored.rides.first, open.endedAt == nil, distanceKm >= 0,
              Int((distanceKm * 10).rounded()) != Int((open.distanceKm * 10).rounded()) else { return }
        stored.rides[0].distanceKm = distanceKm
        stored.rides[0].updatedAt = now
        persist()
    }

    func finish(now: Date = Date()) {
        guard let open = stored.rides.first, open.endedAt == nil else { return }
        if open.distanceKm < Self.minRideKm - 0.001 {
            stored.rides.removeFirst()
        } else {
            stored.rides[0].endedAt = now
            stored.totalRides += 1
            stored.totalKm += open.distanceKm
        }
        persist()
    }

    private func closeOrphan() {
        if let open = stored.rides.first, open.endedAt == nil { finish(now: open.updatedAt) }
    }

    private func persist() {
        defaults.set(try? JSONEncoder().encode(stored), forKey: Self.key)
    }
}
