import Back2BackCore
import SwiftUI

/// The graphite look shared by the next-up card, the banner and the setup button.
enum Brand {
    static let graphite = LinearGradient(
        colors: [
            Color(red: 0.04, green: 0.045, blue: 0.06),
            Color(red: 0.15, green: 0.16, blue: 0.19),
            Color(red: 0.36, green: 0.39, blue: 0.45),
        ],
        startPoint: .topLeading, endPoint: .bottomTrailing)
    static let ink = Color(white: 0.08)
}

/// The dropdown under the menu bar item.
struct DayView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if model.needsSetup {
                HStack {
                    Text("Back2Back").font(.system(size: 15, weight: .semibold))
                    Spacer()
                    optionsMenu
                }
                .padding(.leading, 16)
                .padding(.trailing, 12)
                .padding(.top, 14)
                setup
                    .padding(16)
            } else {
                NextUpCard(nextUp: model.nextUp, now: model.now, onJoin: model.join) {
                    optionsMenu.environment(\.colorScheme, .dark)
                }
                .padding(10)

                if !model.rows.isEmpty {
                    SectionLabel("Today")
                    DayContent(rows: model.rows, now: model.now, colorFor: model.color(forCalendar:), onJoin: model.join)
                        .padding(.bottom, 10)
                } else {
                    Text("No meetings today.")
                        .font(.system(size: 12))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 20)
                        .padding(.top, 2)
                        .padding(.bottom, 14)
                }
            }
        }
        .frame(width: 320)
        .onAppear { model.syncNow() }
    }

    private var optionsMenu: some View {
        Menu {
            Button("Settings…") { model.showSettings() }
            Button("Add a calendar…") { model.showWelcome() }
            Button("Refresh now") { model.syncNow() }
            Divider()
            Button("Quit Back2Back") { NSApp.terminate(nil) }
        } label: {
            Image(systemName: "ellipsis")
                .font(.system(size: 13, weight: .semibold))
        }
        .menuStyle(.borderlessButton)
        .menuIndicator(.hidden)
        .fixedSize()
        .accessibilityLabel("Options")
    }

    @ViewBuilder private var setup: some View {
        switch model.access {
        case .fullAccess:
            SetupMessage(
                title: "Add your calendar",
                message: "Your Mac doesn't have your Google calendar yet. Add it once and your meetings show up here.",
                button: "Show me how",
                action: model.showWelcome)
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
            Button(action: action) {
                Text(button)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .frame(height: 32)
                    .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(Brand.graphite))
            }
            .buttonStyle(.plain)
            .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

struct SectionLabel: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text.uppercased())
            .font(.system(size: 10, weight: .semibold))
            .tracking(1.2)
            .foregroundStyle(.secondary)
            .padding(.horizontal, 20)
            .padding(.top, 6)
            .padding(.bottom, 6)
    }
}

/// The card at the top: the meeting that matters right now, a big countdown, one Join button.
struct NextUpCard<Accessory: View>: View {
    let nextUp: NextUp?
    let now: Date
    let onJoin: (Meeting) -> Void
    @ViewBuilder let accessory: Accessory

    private var label: String {
        nextUp?.kind == .current ? "Now" : "Next up"
    }

    /// Big and small text pairs, like ("12", "min") or ("1", "h"), ("19", "m").
    private var countdown: [(big: String, small: String)] {
        guard let nextUp else { return [] }
        func parts(_ minutes: Int, suffix: String) -> [(String, String)] {
            let minutes = max(0, minutes)
            if minutes < 60 { return [("\(minutes)", "min" + suffix)] }
            let rest = minutes % 60
            return rest == 0
                ? [("\(minutes / 60)", "h" + suffix)]
                : [("\(minutes / 60)", "h"), ("\(rest)", "m" + suffix)]
        }
        switch nextUp.kind {
        case .upcomingToday:
            return parts(ShortDuration.minutesUntil(nextUp.meeting.start, from: now), suffix: "")
        case .current:
            return parts(ShortDuration.minutesUntil(nextUp.meeting.end, from: now), suffix: " left")
        case .laterDay:
            let time = nextUp.meeting.start.formatted(date: .omitted, time: .shortened)
            let pieces = time.split(whereSeparator: { $0.isWhitespace }).map(String.init)
            let day = nextUp.meeting.start.formatted(.dateTime.weekday(.abbreviated))
            if pieces.count == 2 { return [(pieces[0], "\(pieces[1]) · \(day)")] }
            return [(time, day)]
        }
    }

    private var detail: String {
        guard let meeting = nextUp?.meeting else { return "" }
        return (meeting.start..<meeting.end).formatted(date: .omitted, time: .shortened)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Text(label.uppercased())
                    .font(.system(size: 10, weight: .semibold))
                    .tracking(1.2)
                    .foregroundStyle(.white.opacity(0.7))
                Spacer()
                accessory
            }

            if let nextUp {
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    ForEach(Array(countdown.enumerated()), id: \.offset) { _, part in
                        Text(part.big)
                            .font(.system(size: 50, weight: .bold, design: .rounded).monospacedDigit())
                        Text(part.small)
                            .font(.system(size: 16, weight: .medium, design: .rounded))
                            .foregroundStyle(.white.opacity(0.7))
                            .padding(.trailing, 3)
                    }
                }
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .padding(.top, 2)

                HStack(alignment: .bottom, spacing: 10) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(nextUp.meeting.title)
                            .font(.system(size: 15, weight: .semibold))
                            .lineLimit(1)
                            .truncationMode(.tail)
                        Text(detail)
                            .font(.system(size: 11).monospacedDigit())
                            .foregroundStyle(.white.opacity(0.7))
                    }
                    Spacer(minLength: 0)
                    if let link = nextUp.meeting.link {
                        Button { onJoin(nextUp.meeting) } label: {
                            HStack(spacing: 5) {
                                Text("Join")
                                Image(systemName: "arrow.up.right")
                                    .font(.system(size: 10, weight: .bold))
                            }
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(Brand.ink)
                            .padding(.horizontal, 13)
                            .frame(height: 32)
                            .background(RoundedRectangle(cornerRadius: 9, style: .continuous).fill(.white))
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .help("Join on \(link.service.rawValue)")
                    }
                }
                .padding(.top, 2)
            } else {
                Text("Nothing coming up")
                    .font(.system(size: 20, weight: .bold, design: .rounded))
                    .padding(.top, 8)
                Text("No meetings in the next week.")
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.7))
                    .padding(.top, 2)
            }
        }
        .foregroundStyle(.white)
        .padding(16)
        .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Brand.graphite))
    }
}

/// Today's timeline: meetings, the red now-line, and free time between meetings.
/// Takes plain data so it can be drawn with sample meetings.
struct DayContent: View {
    let rows: [TimelineRow]
    let now: Date
    let colorFor: (String) -> Color
    let onJoin: (Meeting) -> Void

    private let timeWidth: CGFloat = 58

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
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

    private func meetingRow(_ meeting: Meeting, _ state: MeetingState) -> some View {
        HStack(spacing: 9) {
            Text(meeting.start.formatted(date: .omitted, time: .shortened))
                .font(.system(size: 11, weight: .medium).monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: timeWidth, alignment: .leading)
            Circle()
                .fill(colorFor(meeting.calendarID))
                .frame(width: 6, height: 6)
            Text(meeting.title)
                .font(.system(size: 13, weight: state == .current ? .semibold : .medium))
                .lineLimit(1)
                .truncationMode(.tail)
            if state == .current {
                Text("Now")
                    .font(.system(size: 10, weight: .semibold))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Color.primary.opacity(0.09)))
                    .fixedSize()
            }
            Spacer(minLength: 4)
            if state != .past, let link = meeting.link {
                Button { onJoin(meeting) } label: {
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 10, weight: .bold))
                        .frame(width: 24, height: 22)
                        .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(Color.primary.opacity(0.07)))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("Join on \(link.service.rawValue)")
                .accessibilityLabel("Join \(meeting.title)")
            }
        }
        .padding(.horizontal, 20)
        .frame(minHeight: 30)
        .opacity(state == .past ? 0.4 : 1)
    }

    private func nowRow(_ date: Date) -> some View {
        HStack(spacing: 9) {
            Text(date.formatted(date: .omitted, time: .shortened))
                .font(.system(size: 11, weight: .semibold).monospacedDigit())
                .foregroundStyle(.red)
                .frame(width: timeWidth, alignment: .leading)
            Circle()
                .fill(.red)
                .frame(width: 6, height: 6)
            Rectangle()
                .fill(.red.opacity(0.55))
                .frame(height: 1)
        }
        .padding(.horizontal, 20)
        .frame(minHeight: 20)
        .accessibilityLabel("Now, \(date.formatted(date: .omitted, time: .shortened))")
    }

    private func freeRow(_ minutes: Int) -> some View {
        HStack(spacing: 8) {
            Color.clear.frame(width: timeWidth + 15, height: 1)
            Text("\(ShortDuration.text(minutes: minutes)) free")
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.tertiary)
                .fixedSize()
            Rectangle()
                .fill(Color.primary.opacity(0.08))
                .frame(height: 1)
        }
        .padding(.horizontal, 20)
        .frame(minHeight: 18)
    }
}
