import Back2BackCore
import SwiftUI

/// The dropdown under the menu bar item.
struct DayView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            Divider()
            content
                .padding(.horizontal, 14)
                .padding(.vertical, 12)
            if !model.needsSetup {
                Divider()
                footer
            }
        }
        .frame(width: 340)
        .onAppear { model.syncNow() }
    }

    private var footer: some View {
        HStack(spacing: 6) {
            if let loaded = model.lastLoaded {
                Text("Updated \(loaded.formatted(date: .omitted, time: .shortened))")
            }
            Spacer()
            Button("Refresh", action: model.syncNow)
                .buttonStyle(.link)
        }
        .font(.caption)
        .foregroundStyle(.secondary)
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }

    private var header: some View {
        HStack {
            Text(model.now.formatted(.dateTime.weekday(.wide).month().day()))
                .font(.headline)
            Spacer()
            Menu {
                Button("Settings…") { model.showSettings() }
                Button("Add a calendar…") { model.showWelcome() }
                Divider()
                Button("Quit Back2Back") { NSApp.terminate(nil) }
            } label: {
                Image(systemName: "gearshape")
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .accessibilityLabel("Options")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }

    @ViewBuilder private var content: some View {
        switch model.access {
        case .fullAccess:
            if model.connectedAccounts.isEmpty {
                SetupMessage(
                    title: "Add your calendar",
                    message: "Your Mac doesn't have your Google calendar yet. Add it once and your meetings show up here.",
                    button: "Show me how",
                    action: model.showWelcome)
            } else if model.meetings.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("No meetings today.")
                        .foregroundStyle(.secondary)
                    Button("Missing a calendar? Add an account", action: model.showWelcome)
                        .buttonStyle(.link)
                        .font(.caption)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                DayContent(rows: model.rows, colorFor: model.color(forCalendar:), onJoin: model.join)
            }
        case .notDetermined:
            SetupMessage(
                title: "Connect your calendar",
                message: "Back2Back reads the calendars on this Mac. Nothing leaves your computer.",
                button: "Allow calendar access",
                action: model.requestAccess)
        default:
            SetupMessage(
                title: "Calendar access is off",
                message: "Turn on full calendar access for Back2Back in Privacy settings.",
                button: "Open Privacy settings",
                action: model.openCalendarPrivacy)
        }
    }
}

struct SetupMessage: View {
    let title: String
    let message: String
    let button: String
    let action: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.headline)
            Text(message)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Button(button, action: action)
                .buttonStyle(.borderedProminent)
                .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The timeline itself. Takes plain data so it can be drawn with sample meetings.
struct DayContent: View {
    let rows: [TimelineRow]
    let colorFor: (String) -> Color
    let onJoin: (Meeting) -> Void

    private let timeWidth: CGFloat = 64

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            ForEach(rows) { row in
                switch row {
                case .meeting(let meeting, let state):
                    meetingRow(meeting, state)
                case .now(let date):
                    nowRow(date)
                case .free(_, let minutes):
                    freeRow(minutes)
                }
            }
        }
    }

    private func time(_ date: Date) -> Text {
        Text(date.formatted(date: .omitted, time: .shortened))
            .font(.caption.monospacedDigit())
    }

    private func meetingRow(_ meeting: Meeting, _ state: MeetingState) -> some View {
        HStack(spacing: 8) {
            time(meeting.start)
                .foregroundStyle(state == .past ? .tertiary : .secondary)
                .frame(width: timeWidth, alignment: .leading)
            RoundedRectangle(cornerRadius: 1.5)
                .fill(colorFor(meeting.calendarID).opacity(state == .past ? 0.35 : 1))
                .frame(width: 3, height: 22)
            Text(meeting.title)
                .fontWeight(state == .current ? .semibold : .regular)
                .foregroundStyle(state == .past ? .secondary : .primary)
                .lineLimit(1)
                .truncationMode(.tail)
            Spacer(minLength: 4)
            if state != .past, let link = meeting.link {
                Button("Join") { onJoin(meeting) }
                    .controlSize(.small)
                    .help("Join on \(link.service.rawValue)")
            }
        }
        .frame(minHeight: 26)
    }

    private func nowRow(_ date: Date) -> some View {
        HStack(spacing: 8) {
            time(date)
                .foregroundStyle(.red)
                .frame(width: timeWidth, alignment: .leading)
            Rectangle()
                .fill(.red)
                .frame(height: 1)
        }
        .accessibilityLabel("Now, \(date.formatted(date: .omitted, time: .shortened))")
    }

    private func freeRow(_ minutes: Int) -> some View {
        HStack(spacing: 8) {
            Color.clear.frame(width: timeWidth, height: 1)
            Text("Free for \(ShortDuration.text(minutes: minutes))")
                .font(.caption)
                .foregroundStyle(.tertiary)
                .padding(.leading, 11)
        }
    }
}
