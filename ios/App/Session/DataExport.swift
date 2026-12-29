import Foundation

/// The same document the Android app exports. Coordinates and the rider name
/// are left out because the file is meant to be shared.
enum DataExport {
    static func json(rides: RideLog, parked: ParkingRecorder.Spot?, theme: ThemeMode, now: Date = Date()) -> String {
        func millis(_ date: Date) -> Int64 { Int64((date.timeIntervalSince1970 * 1000).rounded()) }
        let root: [String: Any] = [
            "format": "tvsride-export",
            "version": 1,
            "exportedAt": millis(now),
            "rides": rides.rides.map { ride -> [String: Any] in
                [
                    "startedAt": millis(ride.startedAt),
                    "endedAt": ride.endedAt.map { millis($0) as Any } ?? NSNull(),
                    "distanceKm": ride.distanceKm,
                ]
            },
            "rideTotalCount": rides.totalRides,
            "rideTotalDistanceKm": rides.totalKm,
            "parked": parked.map { ["atMillis": millis($0.at)] as Any } ?? NSNull(),
            "prefs": ["theme": theme.rawValue],
        ]
        let data = try? JSONSerialization.data(withJSONObject: root, options: [.prettyPrinted, .sortedKeys])
        return data.flatMap { String(data: $0, encoding: .utf8) } ?? "{}"
    }
}
