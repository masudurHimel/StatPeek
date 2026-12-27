import AppKit
import Combine

/// Runs update checks: when the user clicks "Check now", or once a day if they
/// turned automatic checks on. There is no third way to start one.
@MainActor
final class UpdateModel: ObservableObject {
    @Published private(set) var isChecking = false
    @Published private(set) var result: UpdateChecker.Result?

    private let settings: AppSettings
    private let version: String
    private let check: () async -> UpdateChecker.Result
    private var timer: Timer?
    private var observer: AnyCancellable?

    init(settings: AppSettings, version: String = UpdateChecker.currentVersion,
         check: @escaping () async -> UpdateChecker.Result = UpdateChecker.check) {
        self.settings = settings
        self.version = version
        self.check = check
        observer = settings.$checksForUpdates.sink { [weak self] isOn in
            self?.setAutomatic(isOn)
        }
    }

    var availableVersion: String? {
        if case .available(let version) = result { return version }
        return nil
    }

    var status: String {
        if isChecking { return "Checking…" }
        switch result {
        case .available(let latest): return "Version \(latest) is available"
        case .upToDate: return "Version \(version) is up to date"
        case .failed, nil: return "Version \(version)"
        }
    }

    var problem: String? {
        if case .failed(let message) = result, !isChecking { return message }
        return nil
    }

    func checkNow() async {
        guard !isChecking else { return }
        isChecking = true
        settings.lastUpdateCheck = Date()
        result = await check()
        isChecking = false
    }

    /// Opens the release in the user's browser. StatPeek downloads nothing.
    func openReleasePage() {
        NSWorkspace.shared.open(UpdateChecker.releasesPage)
    }

    private func setAutomatic(_ isOn: Bool) {
        timer?.invalidate()
        timer = nil
        guard isOn else { return }
        let timer = Timer(timeInterval: 3600, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkIfDue() }
        }
        timer.tolerance = 600
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
        checkIfDue()
    }

    private func checkIfDue() {
        guard UpdateChecker.isDue(last: settings.lastUpdateCheck, now: Date()) else { return }
        Task { await checkNow() }
    }
}
