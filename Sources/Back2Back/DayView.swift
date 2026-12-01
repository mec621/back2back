import Back2BackCore
import SwiftUI

/// The dropdown under the menu bar item.
struct DayView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            content
                .padding(.horizontal, 8)
                .padding(.top, 4)
                .padding(.bottom, 10)
        }
        .frame(width: 340)
        .onAppear { model.syncNow() }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 1) {
                Text("Today")
                    .font(.system(size: 17, weight: .semibold))
                Text(model.now.formatted(.dateTime.weekday(.wide).month(.wide).day()))
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Menu {
                Button("Settings…") { model.showSettings() }
                Button("Add a calendar…") { model.showWelcome() }
                Button("Refresh now") { model.syncNow() }
                Divider()
                Button("Quit Back2Back") { NSApp.terminate(nil) }
            } label: {
                Image(systemName: "ellipsis.circle")
                    .font(.system(size: 15))
                    .foregroundStyle(.secondary)
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .accessibilityLabel("Options")
        }
        .padding(.leading, 16)
        .padding(.trailing, 12)
        .padding(.top, 14)
        .padding(.bottom, 6)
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
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
            } else {
                DayContent(rows: model.rows, now: model.now, colorFor: model.color(forCalendar:), onJoin: model.join)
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
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
    }
}

/// The timeline itself. Takes plain data so it can be drawn with sample meetings.
struct DayContent: View {
    let rows: [TimelineRow]
    let now: Date
    let colorFor: (String) -> Color
    let onJoin: (Meeting) -> Void

    /// The next meeting you can join gets the one blue button.
    private var primaryID: String? {
        for case .meeting(let meeting, let state) in rows where state != .past && meeting.link != nil {
            return meeting.id
        }
        return nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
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

    private func detail(_ meeting: Meeting, _ state: MeetingState) -> String {
        if state == .current {
            let left = ShortDuration.minutesUntil(meeting.end, from: now)
            return "Now · \(ShortDuration.text(minutes: left)) left"
        }
        let range = (meeting.start..<meeting.end).formatted(date: .omitted, time: .shortened)
        let minutes = Int(meeting.end.timeIntervalSince(meeting.start) / 60)
        return "\(range) · \(ShortDuration.text(minutes: minutes))"
    }

    private func meetingRow(_ meeting: Meeting, _ state: MeetingState) -> some View {
        let color = colorFor(meeting.calendarID)
        return HStack(spacing: 10) {
            Capsule()
                .fill(color)
                .frame(width: 3.5, height: 30)
            VStack(alignment: .leading, spacing: 2) {
                Text(meeting.title)
                    .font(.system(size: 13, weight: .medium))
                    .lineLimit(1)
                    .truncationMode(.tail)
                Text(detail(meeting, state))
                    .font(.system(size: 11).monospacedDigit())
                    .foregroundStyle(state == .current ? AnyShapeStyle(color) : AnyShapeStyle(.secondary))
            }
            Spacer(minLength: 6)
            if state != .past, let link = meeting.link {
                Button("Join") { onJoin(meeting) }
                    .buttonStyle(JoinPillStyle(prominent: meeting.id == primaryID))
                    .help("Join on \(link.service.rawValue)")
            }
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 7)
        .background(
            RoundedRectangle(cornerRadius: 9, style: .continuous)
                .fill(color.opacity(state == .current ? 0.13 : 0)))
        .opacity(state == .past ? 0.45 : 1)
    }

    private func nowRow(_ date: Date) -> some View {
        HStack(spacing: 6) {
            Circle()
                .fill(.red)
                .frame(width: 6, height: 6)
            Text(date.formatted(date: .omitted, time: .shortened))
                .font(.system(size: 10, weight: .semibold).monospacedDigit())
                .foregroundStyle(.red)
            Rectangle()
                .fill(.red.opacity(0.5))
                .frame(height: 1)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
        .accessibilityLabel("Now, \(date.formatted(date: .omitted, time: .shortened))")
    }

    private func freeRow(_ minutes: Int) -> some View {
        HStack(spacing: 8) {
            line
            Text("\(ShortDuration.text(minutes: minutes)) free")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.tertiary)
            line
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 3)
    }

    private var line: some View {
        Rectangle()
            .fill(Color.primary.opacity(0.08))
            .frame(height: 1)
    }
}

/// A pill-shaped Join button. Blue for the next meeting, quiet for the rest.
struct JoinPillStyle: ButtonStyle {
    let prominent: Bool

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(prominent ? Color.white : Color.accentColor)
            .padding(.horizontal, 13)
            .frame(height: 24)
            .background(
                Capsule().fill(prominent ? Color.accentColor : Color.accentColor.opacity(0.12)))
            .opacity(configuration.isPressed ? 0.7 : 1)
            .contentShape(Capsule())
    }
}
