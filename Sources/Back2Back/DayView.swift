import Back2BackCore
import SwiftUI

/// The charcoal and slate blue look shared by the dropdown, the banner and setup.
enum Brand {
    static let panel = Color(red: 0.09, green: 0.095, blue: 0.105)
    static let bloom = Color(red: 0.36, green: 0.47, blue: 0.68)
    static let accent = Color(red: 0.62, green: 0.74, blue: 0.96)
    static let text = Color.white
    static let secondary = Color.white.opacity(0.5)
    static let faint = Color.white.opacity(0.35)
    static let glass = Color.white.opacity(0.06)
    static let glassBorder = Color.white.opacity(0.14)
    static let ink = Color(white: 0.06)

    /// Charcoal with a soft slate blue glow coming down from the top.
    static func background(glowRadius: CGFloat = 250) -> some View {
        ZStack {
            panel
            RadialGradient(colors: [bloom.opacity(0.55), .clear], center: .top, startRadius: 0, endRadius: glowRadius)
        }
    }
}

/// White rounded rectangle with dark text. The one primary action on a dark surface.
struct PrimaryButtonLabel: View {
    let text: String
    var arrow = false
    var height: CGFloat = 32
    var size: CGFloat = 13

    var body: some View {
        HStack(spacing: 5) {
            Text(text)
            if arrow {
                Image(systemName: "arrow.up.right").font(.system(size: size - 3, weight: .bold))
            }
        }
        .font(.system(size: size, weight: .semibold))
        .foregroundStyle(Brand.ink)
        .padding(.horizontal, height * 0.42)
        .frame(height: height)
        .background(RoundedRectangle(cornerRadius: 6, style: .continuous).fill(.white))
        .contentShape(Rectangle())
    }
}

/// The dropdown under the menu bar item.
struct DayView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if model.needsSetup {
                HStack {
                    Text("Back2Back")
                        .font(.system(size: 15, weight: .semibold))
                        .foregroundStyle(Brand.text)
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
                    optionsMenu
                }
                .padding(8)

                if !model.rows.isEmpty {
                    DayContent(rows: model.rows, now: model.now, onJoin: model.join)
                        .padding(.top, 4)
                        .padding(.bottom, 12)
                } else {
                    Text("No meetings today.")
                        .font(.system(size: 12))
                        .foregroundStyle(Brand.secondary)
                        .padding(.horizontal, 16)
                        .padding(.top, 4)
                        .padding(.bottom, 14)
                }
            }
        }
        .frame(width: 320)
        .background(Brand.background())
        .environment(\.colorScheme, .dark)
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
                message: "Back2Back shows the calendars on your Mac, and your Google calendar isn't on it yet.",
                button: "Add Google Calendar",
                action: model.showWelcome)
        case .notDetermined:
            SetupMessage(
                title: "Connect your calendar",
                message: "Back2Back only reads your calendar, and nothing leaves your Mac.",
                button: "Connect calendar",
                action: model.requestAccess)
        default:
            SetupMessage(
                title: "Calendar access is off",
                message: "Back2Back needs full access to your calendar. You can turn it on in System Settings.",
                button: "Open System Settings",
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
            Text(title)
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(Brand.text)
            Text(message)
                .font(.system(size: 12))
                .foregroundStyle(Brand.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Button(action: action) { PrimaryButtonLabel(text: button) }
                .buttonStyle(.plain)
                .padding(.top, 6)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The glass card at the top: the meeting that matters right now, a big countdown, one Join button.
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
                    .foregroundStyle(.white.opacity(0.6))
                Spacer()
                accessory
                    .foregroundStyle(.white.opacity(0.6))
            }

            if let nextUp {
                HStack(alignment: .firstTextBaseline, spacing: 5) {
                    ForEach(Array(countdown.enumerated()), id: \.offset) { _, part in
                        Text(part.big)
                            .font(.system(size: 48, weight: .semibold, design: .rounded).monospacedDigit())
                        Text(part.small)
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(.white.opacity(0.6))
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
                            .foregroundStyle(.white.opacity(0.6))
                    }
                    Spacer(minLength: 0)
                    if let link = nextUp.meeting.link {
                        Button { onJoin(nextUp.meeting) } label: {
                            PrimaryButtonLabel(text: "Join", arrow: true)
                        }
                        .buttonStyle(.plain)
                        .help("Join on \(link.service.rawValue)")
                    }
                }
                .padding(.top, 2)
            } else {
                Text("Nothing coming up")
                    .font(.system(size: 20, weight: .semibold, design: .rounded))
                    .padding(.top, 8)
                Text("No meetings in the next week.")
                    .font(.system(size: 11))
                    .foregroundStyle(.white.opacity(0.6))
                    .padding(.top, 2)
            }
        }
        .foregroundStyle(Brand.text)
        .padding(14)
        .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Brand.glass))
        .overlay(RoundedRectangle(cornerRadius: 8, style: .continuous).strokeBorder(Brand.glassBorder, lineWidth: 1.25))
    }
}

/// Today as a rail: a dot for each meeting, a glowing dot where you are now,
/// and the free time between meetings. Takes plain data so it can be drawn with samples.
struct DayContent: View {
    let rows: [TimelineRow]
    let now: Date
    let onJoin: (Meeting) -> Void

    private func clock(_ date: Date) -> String {
        // "1:00 PM" becomes "1:00". The rail is in order, so AM and PM are clear from position.
        let full = date.formatted(date: .omitted, time: .shortened)
        return full.split(whereSeparator: { $0.isWhitespace }).first.map(String.init) ?? full
    }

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

    private func time(_ date: Date, highlighted: Bool = false) -> some View {
        Text(clock(date))
            .font(.system(size: 11, weight: highlighted ? .semibold : .medium).monospacedDigit())
            .foregroundStyle(highlighted ? Brand.accent : Brand.secondary)
            .frame(width: 40, alignment: .trailing)
    }

    private func rail<Node: View>(@ViewBuilder node: () -> Node) -> some View {
        ZStack {
            Rectangle().fill(Color.white.opacity(0.14)).frame(width: 1.5)
            node()
        }
        .frame(width: 10)
    }

    private var glowingDot: some View {
        Circle()
            .fill(Brand.accent)
            .frame(width: 9, height: 9)
            .shadow(color: Brand.accent.opacity(0.9), radius: 5)
    }

    private func meetingRow(_ meeting: Meeting, _ state: MeetingState) -> some View {
        HStack(spacing: 10) {
            time(meeting.start, highlighted: state == .current)
            rail {
                switch state {
                case .past:
                    Circle().fill(Brand.panel).frame(width: 8, height: 8)
                        .overlay(Circle().strokeBorder(Color.white.opacity(0.3), lineWidth: 1.5))
                case .current:
                    glowingDot
                case .upcoming:
                    Circle().fill(.white).frame(width: 7, height: 7)
                }
            }
            Text(meeting.title)
                .font(.system(size: 13, weight: state == .current ? .semibold : .medium))
                .foregroundStyle(Brand.text.opacity(state == .past ? 0.45 : 1))
                .lineLimit(1)
                .truncationMode(.tail)
            if state == .current {
                Text("Now")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(Brand.accent)
                    .fixedSize()
            }
            Spacer(minLength: 4)
            if state != .past, let link = meeting.link {
                Button { onJoin(meeting) } label: {
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(.white.opacity(0.8))
                        .frame(width: 24, height: 22)
                        .background(RoundedRectangle(cornerRadius: 5, style: .continuous).fill(Color.white.opacity(0.08)))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help("Join on \(link.service.rawValue)")
                .accessibilityLabel("Join \(meeting.title)")
            }
        }
        .frame(height: 32)
        .padding(.horizontal, 14)
    }

    private func nowRow(_ date: Date) -> some View {
        HStack(spacing: 10) {
            time(date, highlighted: true)
            rail { glowingDot }
            Rectangle()
                .fill(Brand.accent.opacity(0.6))
                .frame(height: 1)
        }
        .frame(height: 22)
        .padding(.horizontal, 14)
        .accessibilityLabel("Now, \(date.formatted(date: .omitted, time: .shortened))")
    }

    private func freeRow(_ minutes: Int) -> some View {
        HStack(spacing: 10) {
            Color.clear.frame(width: 40, height: 1)
            rail { EmptyView() }
            Text("\(ShortDuration.text(minutes: minutes)) free")
                .font(.system(size: 10.5))
                .foregroundStyle(Brand.faint)
            Spacer()
        }
        .frame(height: 22)
        .padding(.horizontal, 14)
    }
}
