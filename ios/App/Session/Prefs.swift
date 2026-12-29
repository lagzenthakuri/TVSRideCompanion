import SwiftUI

/// The models that share the Ntorq frame table, which is the only one ported.
enum VehicleModel: String, CaseIterable {
    case ntorq125 = "NTORQ_125_RACE"
    case ntorq150 = "NTORQ"
    case raider125 = "RAIDER_125"
    case raider180 = "RAIDER_180"

    var displayName: String {
        switch self {
        case .ntorq125: return "Ntorq 125 Race"
        case .ntorq150: return "Ntorq 150 (SX)"
        case .raider125: return "Raider 125"
        case .raider180: return "Raider 180"
        }
    }
}

enum ThemeMode: String, CaseIterable {
    case light = "LIGHT", dark = "DARK", auto = "AUTO"

    var label: String { rawValue.capitalized }

    var colorScheme: ColorScheme? {
        switch self {
        case .light: return .light
        case .dark: return .dark
        case .auto: return nil
        }
    }
}

enum HomeCard: String, CaseIterable {
    case shortcuts, connect, parked, link

    var label: String {
        switch self {
        case .shortcuts: return "Overview / Last parked shortcuts"
        case .connect: return "Connect card"
        case .parked: return "Last parked"
        case .link: return "Link status"
        }
    }
}

final class Prefs: ObservableObject {
    @Published var theme: ThemeMode { didSet { defaults.set(theme.rawValue, forKey: "theme") } }
    @Published var autoConnect: Bool { didSet { defaults.set(autoConnect, forKey: "autoConnect") } }
    @Published var keepScreenOn: Bool { didSet { defaults.set(keepScreenOn, forKey: "keepScreenOn") } }
    @Published var onlyClusters: Bool { didSet { defaults.set(onlyClusters, forKey: "onlyClusters") } }
    @Published var hiddenCards: Set<String> { didSet { defaults.set(Array(hiddenCards), forKey: "hiddenCards") } }

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        theme = defaults.string(forKey: "theme").flatMap(ThemeMode.init) ?? .auto
        autoConnect = defaults.object(forKey: "autoConnect") as? Bool ?? true
        keepScreenOn = defaults.bool(forKey: "keepScreenOn")
        onlyClusters = defaults.bool(forKey: "onlyClusters")
        hiddenCards = Set(defaults.stringArray(forKey: "hiddenCards") ?? [])
    }

    func shows(_ card: HomeCard) -> Bool { !hiddenCards.contains(card.rawValue) }

    func set(_ card: HomeCard, visible: Bool) {
        if visible { hiddenCards.remove(card.rawValue) } else { hiddenCards.insert(card.rawValue) }
    }
}
