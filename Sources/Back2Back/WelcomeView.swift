import AppKit
import EventKit
import SwiftUI

@MainActor
final class WelcomeWindowController {
    static let shared = WelcomeWindowController()
    private var window: NSWindow?

    func show(model: AppModel) {
        if window == nil {
            let hosting = NSHostingController(rootView: WelcomeView().environmentObject(model))
            let window = NSWindow(contentViewController: hosting)
            window.title = "Set up Back2Back"
            window.styleMask = [.titled, .closable]
            window.isReleasedWhenClosed = false
            window.center()
            self.window = window
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    func close() {
        window?.close()
    }
}

/// The first thing people see. Two steps, each with one button, each showing
/// a checkmark as soon as it is done.
struct WelcomeView: View {
    @EnvironmentObject private var model: AppModel

    private var accessDone: Bool { model.hasAccess }
    private var accountDone: Bool { model.hasAccess && !model.connectedAccounts.isEmpty }
    private var accessBlocked: Bool {
        model.access != .notDetermined && model.access != .fullAccess
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            content
        }
        .padding(24)
        .frame(width: 480)
        .fixedSize(horizontal: false, vertical: true)
    }

    @ViewBuilder private var content: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("Welcome to Back2Back")
                .font(.title2.weight(.semibold))
            Text("Two steps and your meetings show up in the menu bar.")
                .foregroundStyle(.secondary)
        }

        StepCard(number: 1, done: accessDone, title: "Let Back2Back read your calendar") {
            Text("It only reads your events. Nothing leaves this Mac.")
                .foregroundStyle(.secondary)
            if !accessDone {
                if accessBlocked {
                    Text("Access is turned off. Switch Back2Back to Full Access in Privacy settings.")
                        .foregroundStyle(.secondary)
                    Button("Open Privacy settings", action: model.openCalendarPrivacy)
                        .buttonStyle(.borderedProminent)
                } else {
                    Button("Allow calendar access", action: model.requestAccess)
                        .buttonStyle(.borderedProminent)
                }
            }
        }

        StepCard(number: 2, done: accountDone, title: "Add your Google account to this Mac") {
            if accountDone {
                Text("Found on this Mac: \(model.connectedAccounts.map(\.title).joined(separator: ", ")).")
                    .foregroundStyle(.secondary)
                Text("Don't see your Google account in that list? Add it below.")
                    .foregroundStyle(.secondary)
                Button("Add another account", action: model.openInternetAccounts)
            } else {
                Text("This opens System Settings. Click Add Account, choose Google, sign in, and leave Calendars turned on. You sign in with Google directly, so Back2Back never sees your password.")
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Add Google account", action: model.openInternetAccounts)
                    .buttonStyle(.borderedProminent)
                if accessDone {
                    Text("This window updates by itself once the account is added.")
                        .font(.caption)
                        .foregroundStyle(.tertiary)
                }
            }
        }

        Divider()

        HStack {
            Toggle("Open Back2Back at login", isOn: Binding(
                get: { model.launchAtLogin },
                set: { model.setLaunchAtLogin($0) }))
            Spacer()
            Button(accountDone ? "Done" : "Finish later", action: model.finishWelcome)
                .keyboardShortcut(.defaultAction)
        }

        Text("You can reopen this from the menu bar item under the gear, and choose which calendars to show in Settings.")
            .font(.caption)
            .foregroundStyle(.tertiary)
            .fixedSize(horizontal: false, vertical: true)
    }
}

private struct StepCard<Content: View>: View {
    let number: Int
    let done: Bool
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Group {
                if done {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                } else {
                    Image(systemName: "\(number).circle")
                        .foregroundStyle(.secondary)
                }
            }
            .font(.title2)
            .accessibilityLabel(done ? "Done" : "Step \(number)")

            VStack(alignment: .leading, spacing: 8) {
                Text(title).font(.headline)
                content
            }
            Spacer(minLength: 0)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color(nsColor: .controlBackgroundColor)))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(Color(nsColor: .separatorColor), lineWidth: 0.5))
    }
}
