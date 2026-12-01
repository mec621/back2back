import AppKit
import EventKit
import SwiftUI

@MainActor
final class WelcomeWindowController {
    static let shared = WelcomeWindowController()
    private var window: NSWindow?

    func show(model: AppModel) {
        if window == nil {
            let hosting = NSHostingController(rootView: SetupView().environmentObject(model))
            let window = NSWindow(contentViewController: hosting)
            window.title = ""
            window.styleMask = [.titled, .closable, .fullSizeContentView]
            window.titlebarAppearsTransparent = true
            window.isMovableByWindowBackground = true
            window.appearance = NSAppearance(named: .darkAqua)
            window.backgroundColor = NSColor(red: 0.09, green: 0.095, blue: 0.105, alpha: 1)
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

/// What the setup window is asking for right now.
enum SetupStage: Equatable {
    case needsAccess
    case accessOff
    case needsAccount
    case ready(accounts: [String])
}

/// The setup window. Picks the stage from the app's state and shows one screen for it.
struct SetupView: View {
    @EnvironmentObject private var model: AppModel

    private var stage: SetupStage {
        switch model.access {
        case .fullAccess:
            let names = model.connectedAccounts.map(\.title)
            return names.isEmpty ? .needsAccount : .ready(accounts: names)
        case .notDetermined:
            return .needsAccess
        default:
            return .accessOff
        }
    }

    var body: some View {
        SetupHero(
            stage: stage,
            primary: {
                switch stage {
                case .needsAccess: model.requestAccess()
                case .accessOff: model.openCalendarPrivacy()
                case .needsAccount: model.openInternetAccounts()
                case .ready: model.finishWelcome()
                }
            },
            addAccount: model.openInternetAccounts)
    }
}

/// One centered screen: icon, a title, one sentence, one button.
struct SetupHero: View {
    let stage: SetupStage
    let primary: () -> Void
    let addAccount: () -> Void

    private var title: String {
        switch stage {
        case .needsAccess: return "Welcome to Back2Back"
        case .accessOff: return "Calendar access is off"
        case .needsAccount: return "Add your calendar"
        case .ready: return "You're all set"
        }
    }

    private var message: String {
        switch stage {
        case .needsAccess:
            return "See your next meeting in the menu bar and join in one click. Back2Back only reads your calendar, and nothing leaves your Mac."
        case .accessOff:
            return "Back2Back needs full access to your calendar. You can turn it on in System Settings."
        case .needsAccount:
            return "Back2Back shows the calendars on your Mac, and your Google calendar isn't on it yet."
        case .ready(let accounts):
            return "Back2Back is showing meetings from \(accounts.formatted(.list(type: .and)))."
        }
    }

    private var button: String {
        switch stage {
        case .needsAccess: return "Connect calendar"
        case .accessOff: return "Open System Settings"
        case .needsAccount: return "Add Google Calendar"
        case .ready: return "Done"
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            AppIconView(size: 76)
                .padding(.bottom, 22)

            Text(title)
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(Brand.text)
                .padding(.bottom, 8)

            Text(message)
                .font(.system(size: 13))
                .foregroundStyle(Brand.secondary)
                .multilineTextAlignment(.center)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: 300)
                .padding(.bottom, 24)

            Button(action: primary) {
                PrimaryButtonLabel(text: button, height: 36)
            }
            .buttonStyle(.plain)
            .keyboardShortcut(.defaultAction)

            footer
                .padding(.top, 22)
        }
        .padding(.top, 48)
        .padding(.horizontal, 40)
        .padding(.bottom, 36)
        .frame(width: 420)
        .background(Brand.background(glowRadius: 300))
        .environment(\.colorScheme, .dark)
    }

    @ViewBuilder private var footer: some View {
        switch stage {
        case .needsAccount:
            VStack(spacing: 12) {
                HStack(spacing: 6) {
                    StepChip("Add Account")
                    chevron
                    StepChip("Google")
                    chevron
                    StepChip("Turn on Calendars")
                }
                Text("Opens System Settings. Meetings appear when you're done.")
                    .multilineTextAlignment(.center)
                    .font(.system(size: 11))
                    .foregroundStyle(Brand.faint)
            }
        case .ready:
            Button("Add another calendar", action: addAccount)
                .buttonStyle(.plain)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Brand.accent)
        case .needsAccess:
            Text("Your Mac will ask you to allow access.")
                .font(.system(size: 11))
                .foregroundStyle(Brand.faint)
        case .accessOff:
            EmptyView()
        }
    }

    private var chevron: some View {
        Image(systemName: "chevron.right")
            .font(.system(size: 8, weight: .semibold))
            .foregroundStyle(Brand.faint)
    }
}

private struct StepChip: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(Color.white.opacity(0.7))
            .padding(.horizontal, 10)
            .frame(height: 22)
            .background(RoundedRectangle(cornerRadius: 5, style: .continuous).fill(Color.white.opacity(0.08)))
    }
}

/// The app icon, drawn in code so it looks the same in the app and in previews.
/// Two meeting blocks with no gap between them. scripts/make-icon.swift draws
/// the same shape for the .icns file.
struct AppIconView: View {
    let size: CGFloat

    var body: some View {
        let unit = size / 84
        ZStack {
            RoundedRectangle(cornerRadius: 19 * unit, style: .continuous)
                .fill(LinearGradient(
                    colors: [Color(red: 0.2, green: 0.24, blue: 0.32), Color(red: 0.07, green: 0.075, blue: 0.09)],
                    startPoint: .top, endPoint: .bottom))
            RoundedRectangle(cornerRadius: 19 * unit, style: .continuous)
                .strokeBorder(Color.white.opacity(0.14), lineWidth: max(1, unit))
            VStack(spacing: 2 * unit) {
                RoundedRectangle(cornerRadius: 6 * unit, style: .continuous)
                    .fill(Brand.accent)
                    .frame(width: 48 * unit, height: 24 * unit)
                RoundedRectangle(cornerRadius: 6 * unit, style: .continuous)
                    .fill(.white)
                    .frame(width: 48 * unit, height: 24 * unit)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
