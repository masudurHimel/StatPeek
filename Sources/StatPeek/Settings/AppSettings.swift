import Foundation

/// Everything StatPeek remembers. It is kept in the app's own preferences file
/// on this Mac.
@MainActor
final class AppSettings: ObservableObject {
    enum Key {
        static let layout = "tileLayout"
        static let refreshInterval = "refreshInterval"
        static let autoCheck = "autoCheckForUpdates"
        static let lastCheck = "lastUpdateCheck"
        static let cpuHistory = "cpuHistory"
        static func shows(_ kind: StatKind) -> String { "show.\(kind.rawValue)" }
    }

    static let refreshChoices = [1, 2, 5]

    private let defaults: UserDefaults
    var onRefreshIntervalChange: (() -> Void)?

    @Published private(set) var enabled: Set<StatKind>

    @Published var layout: TileLayout {
        didSet { defaults.set(layout.encoded, forKey: Key.layout) }
    }

    /// Seconds between readings while the panel is open.
    @Published var refreshInterval: Int {
        didSet {
            defaults.set(refreshInterval, forKey: Key.refreshInterval)
            onRefreshIntervalChange?()
        }
    }

    /// Off until the user turns it on.
    @Published var checksForUpdates: Bool {
        didSet { defaults.set(checksForUpdates, forKey: Key.autoCheck) }
    }

    var lastUpdateCheck: Date? {
        get { defaults.object(forKey: Key.lastCheck) as? Date }
        set { defaults.set(newValue, forKey: Key.lastCheck) }
    }

    /// The CPU graph as it was when the panel last closed.
    var cpuHistory: [Double] {
        get { defaults.object(forKey: Key.cpuHistory) as? [Double] ?? [] }
        set { defaults.set(newValue, forKey: Key.cpuHistory) }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        enabled = Set(StatKind.allCases.filter {
            defaults.object(forKey: Key.shows($0)) as? Bool ?? $0.isOnByDefault
        })
        layout = defaults.string(forKey: Key.layout).map(TileLayout.init(encoded:)) ?? .standard
        let interval = defaults.integer(forKey: Key.refreshInterval)
        refreshInterval = Self.refreshChoices.contains(interval) ? interval : 2
        checksForUpdates = defaults.bool(forKey: Key.autoCheck)
    }

    func setShown(_ kind: StatKind, _ isShown: Bool) {
        if isShown { enabled.insert(kind) } else { enabled.remove(kind) }
        defaults.set(isShown, forKey: Key.shows(kind))
    }
}
