import Foundation

public struct Meeting: Identifiable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let start: Date
    public let end: Date
    public let calendarID: String
    public let link: MeetingLink?

    public init(id: String, title: String, start: Date, end: Date, calendarID: String = "", link: MeetingLink? = nil) {
        self.id = id
        self.title = title
        self.start = start
        self.end = end
        self.calendarID = calendarID
        self.link = link
    }
}

public enum MeetingState: Equatable, Sendable {
    case past, current, upcoming
}

/// One line in the day view: a meeting, the "now" marker, or a stretch of free time.
public enum TimelineRow: Identifiable, Equatable, Sendable {
    case meeting(Meeting, MeetingState)
    case now(Date)
    case free(start: Date, minutes: Int)

    public var id: String {
        switch self {
        case .meeting(let meeting, _): return meeting.id
        case .now: return "now"
        case .free(let start, _): return "free-\(start.timeIntervalSince1970)"
        }
    }
}

public enum DayTimeline {
    /// Gaps shorter than this are not worth calling out.
    public static let minimumFreeMinutes = 30

    public static func rows(meetings: [Meeting], now: Date) -> [TimelineRow] {
        let sorted = meetings.sorted { ($0.start, $0.end) < ($1.start, $1.end) }
        guard !sorted.isEmpty else { return [] }

        var rows: [TimelineRow] = []
        var nowPlaced = false
        var busyUntil: Date?

        for meeting in sorted {
            let state: MeetingState =
                meeting.end <= now ? .past : (meeting.start <= now ? .current : .upcoming)

            if !nowPlaced && state != .past {
                // In a gap, show the now-line. During a meeting, the meeting row says "Now".
                if state == .upcoming { rows.append(.now(now)) }
                nowPlaced = true
            }
            if state == .upcoming {
                let gapStart = max(busyUntil ?? now, now)
                let minutes = Int(meeting.start.timeIntervalSince(gapStart) / 60)
                if minutes >= minimumFreeMinutes {
                    rows.append(.free(start: gapStart, minutes: minutes))
                }
            }
            rows.append(.meeting(meeting, state))
            busyUntil = max(busyUntil ?? meeting.end, meeting.end)
        }
        if !nowPlaced { rows.append(.now(now)) }
        return rows
    }
}

public enum ShortDuration {
    /// 45 -> "45m", 60 -> "1h", 90 -> "1h 30m"
    public static func text(minutes: Int) -> String {
        let minutes = max(0, minutes)
        if minutes < 60 { return "\(minutes)m" }
        let hours = minutes / 60
        let rest = minutes % 60
        return rest == 0 ? "\(hours)h" : "\(hours)h \(rest)m"
    }

    /// Whole minutes until a date, rounded up so "59 seconds away" reads as 1.
    public static func minutesUntil(_ date: Date, from now: Date) -> Int {
        Int((date.timeIntervalSince(now) / 60).rounded(.up))
    }
}

public enum MenuBarTitle {
    /// The literal next meeting, whenever it is.
    /// Today: "Roadmap review in 12m". Another day: "Standup Tue 9:30 AM".
    /// Nil only when nothing is coming up in the meetings given.
    public static func text(
        meetings: [Meeting], now: Date, maxTitleLength: Int = 26,
        calendar: Calendar = .current, locale: Locale = .current
    ) -> String? {
        let sorted = meetings.sorted { $0.start < $1.start }
        if let next = sorted.first(where: { $0.start > now }) {
            let title = shorten(next.title, to: maxTitleLength)
            if calendar.isDate(next.start, inSameDayAs: now) {
                let minutes = ShortDuration.minutesUntil(next.start, from: now)
                return "\(title) in \(ShortDuration.text(minutes: minutes))"
            }
            var style = Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
            style = style.weekday(.abbreviated).hour().minute()
            return "\(title) \(next.start.formatted(style))"
        }
        if let current = sorted.last(where: { $0.start <= now && $0.end > now }) {
            return "\(shorten(current.title, to: maxTitleLength)) now"
        }
        return nil
    }

    static func shorten(_ title: String, to length: Int) -> String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count > length else { return trimmed }
        return trimmed.prefix(length - 1).trimmingCharacters(in: .whitespaces) + "…"
    }
}

/// The meeting the top card is about.
public struct NextUp: Equatable, Sendable {
    public enum Kind: Equatable, Sendable { case current, upcomingToday, laterDay }
    public let meeting: Meeting
    public let kind: Kind

    public init(meeting: Meeting, kind: Kind) {
        self.meeting = meeting
        self.kind = kind
    }
}

public enum NextUpFinder {
    /// If the next meeting starts within this many minutes it takes over the card,
    /// even while another meeting is still running, so the Join button is the right one.
    public static let handoffMinutes = 5

    public static func find(meetings: [Meeting], now: Date, calendar: Calendar = .current) -> NextUp? {
        let sorted = meetings.sorted { $0.start < $1.start }
        let next = sorted.first(where: { $0.start > now })
        let current = sorted.last(where: { $0.start <= now && $0.end > now })

        if let next, current != nil,
           ShortDuration.minutesUntil(next.start, from: now) <= handoffMinutes {
            return NextUp(meeting: next, kind: .upcomingToday)
        }
        if let current { return NextUp(meeting: current, kind: .current) }
        if let next {
            return NextUp(meeting: next, kind: calendar.isDate(next.start, inSameDayAs: now) ? .upcomingToday : .laterDay)
        }
        return nil
    }
}
