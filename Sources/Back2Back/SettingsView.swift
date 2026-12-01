import AppKit
import SwiftUI

@MainActor
final class SettingsWindowController {
    static let shared = SettingsWindowController()
    private var window: NSWindow?

    func show(model: AppModel) {
        if window == nil {
            let hosting = NSHostingController(rootView: SettingsView().environmentObject(model))
            let window = NSWindow(contentViewController: hosting)
            window.title = "Back2Back Settings"
            window.styleMask = [.titled, .closable]
            window.isReleasedWhenClosed = false
            window.center()
            self.window = window
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }
}

struct SettingsView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        Form {
            Section {
                if !model.hasAccess {
                    Text("Allow calendar access from the menu bar item first.")
                        .foregroundStyle(.secondary)
                } else if model.accounts.isEmpty {
                    Text("No calendar accounts on this Mac yet.")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(model.accounts) { account in
                        VStack(alignment: .leading, spacing: 6) {
                            Text(account.title)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                            ForEach(account.calendars) { calendar in
                                Toggle(isOn: Binding(
                                    get: { model.isCalendarShown(calendar.id) },
                                    set: { model.setCalendar(calendar.id, shown: $0) })
                                ) {
                                    HStack(spacing: 6) {
                                        Circle().fill(calendar.color).frame(width: 8, height: 8)
                                        Text(calendar.title)
                                    }
                                }
                            }
                        }
                    }
                }
                Button("Add a Google account…", action: model.openInternetAccounts)
            } header: {
                Text("Calendars")
            } footer: {
                Text("Don't see your calendar? Add your Google account in System Settings > Internet Accounts. You sign in with Google there, so Back2Back never sees your password.")
            }

            Section("Alert") {
                Stepper(
                    "Show the banner \(model.leadMinutes) min before a meeting",
                    value: $model.leadMinutes, in: 1...15)
            }

            Section("General") {
                Toggle("Open at login", isOn: Binding(
                    get: { model.launchAtLogin },
                    set: { model.setLaunchAtLogin($0) }))
            }
        }
        .formStyle(.grouped)
        .frame(width: 440)
        .fixedSize(horizontal: false, vertical: true)
    }
}
