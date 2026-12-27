import ServiceManagement
import SwiftUI

struct SettingsView: View {
    @ObservedObject var settings: AppSettings
    @ObservedObject var store: StatsStore
    @ObservedObject var updates: UpdateModel

    @State private var opensAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginProblem: String?

    var body: some View {
        Form {
            Section("Show in panel") {
                ForEach(StatKind.allCases) { kind in
                    let isAvailable = !store.unavailable.contains(kind)
                    Toggle(isOn: Binding(get: { isAvailable && settings.enabled.contains(kind) },
                                         set: { settings.setShown(kind, $0) })) {
                        Text(kind.label)
                        if !isAvailable { Text("Not available on this Mac") }
                    }
                    .disabled(!isAvailable)
                }
                LabeledContent {
                    Button("Reset") { settings.layout = .standard }
                        .disabled(settings.layout == .standard)
                } label: {
                    Text("Tile layout")
                    Text("Hold ⌘ and drag a tile in the panel")
                }
            }

            Section("General") {
                Toggle(isOn: Binding(get: { opensAtLogin }, set: setOpensAtLogin)) {
                    Text("Open at login")
                    if let loginProblem { Text(loginProblem) }
                }
                Picker("Refresh every", selection: $settings.refreshInterval) {
                    ForEach(AppSettings.refreshChoices, id: \.self) { seconds in
                        Text(seconds == 1 ? "1 second" : "\(seconds) seconds").tag(seconds)
                    }
                }
            }

            Section("Updates") {
                Toggle(isOn: $settings.checksForUpdates) {
                    Text("Check automatically")
                    Text("Once a day. Off means StatPeek never goes online by itself.")
                }
                LabeledContent {
                    if updates.availableVersion != nil {
                        Button("Update…") { updates.openReleasePage() }.buttonStyle(.borderedProminent)
                    } else {
                        Button("Check now") { Task { await updates.checkNow() } }.disabled(updates.isChecking)
                    }
                } label: {
                    Text(updates.status)
                    if let problem = updates.problem { Text(problem) }
                }
            }
        }
        .formStyle(.grouped)
        .toggleStyle(.switch)
        .frame(width: 430)
        .fixedSize(horizontal: false, vertical: true)
    }

    private func setOpensAtLogin(_ isOn: Bool) {
        do {
            if isOn { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            loginProblem = nil
        } catch {
            loginProblem = error.localizedDescription
        }
        opensAtLogin = SMAppService.mainApp.status == .enabled
    }
}
