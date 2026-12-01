import Foundation
import Back2BackCore

// Plain checks that run with `swift run Back2BackChecks`.
// No test framework needed, so this works with only the Command Line Tools installed.
var failures = 0
var checks = 0
func expect(_ condition: Bool, file: StaticString = #fileID, line: UInt = #line) {
    checks += 1
    if !condition {
        failures += 1
        print("FAILED \(file):\(line)")
    }
}

let base = Date(timeIntervalSince1970: 1_800_000_000)
func at(_ minutes: Double) -> Date { base.addingTimeInterval(minutes * 60) }
func meeting(_ id: String, _ start: Double, _ end: Double) -> Meeting {
    Meeting(id: id, title: id, start: at(start), end: at(end))
}

// MARK: MeetingLinkTests
do {
    do { // findsZoomInNotes
        let link = MeetingLink.find(in: [nil, "Join here: https://example.zoom.us/j/123456789?pwd=abc123 thanks"])
        expect(link?.service == .zoom)
        expect(link?.url.absoluteString == "https://example.zoom.us/j/123456789?pwd=abc123")
    }

    do { // zoomBeatsMeet
        let link = MeetingLink.find(in: ["https://meet.google.com/abc-defg-hij", "https://zoom.us/j/55555"])
        expect(link?.service == .zoom)
    }

    do { // findsMeetAndTeams
        expect(MeetingLink.find(in: ["https://meet.google.com/abc-defg-hij"])?.service == .meet)
        expect(MeetingLink.find(in: ["https://teams.microsoft.com/l/meetup-join/19%3ameeting"])?.service == .teams)
    }

    do { // rejectsLookalikesAndUnsafeLinks
        expect(MeetingLink.find(in: ["https://zoom.us.evil.com/j/123"]) == nil)
        expect(MeetingLink.find(in: ["https://evilzoom.us/j/123"]) == nil)
        expect(MeetingLink.find(in: ["http://zoom.us/j/123"]) == nil)
        expect(MeetingLink.find(in: ["https://zoom.us@evil.com/j/123"]) == nil)
        expect(MeetingLink.find(in: ["https://zoom.us/pricing"]) == nil)
        expect(MeetingLink.find(in: ["https://example.com/agenda", "file:///etc/passwd"]) == nil)
    }

    do { // unwrapsGoogleRedirect
        let link = MeetingLink.find(in: ["https://www.google.com/url?q=https://zoom.us/j/987654321&sa=D"])
        expect(link?.url.absoluteString == "https://zoom.us/j/987654321")
    }

    do { // buildsZoomAppLink
        let link = MeetingLink.find(in: ["https://example.zoom.us/j/123456789?pwd=abc123"])
        expect(link?.zoomAppURL?.absoluteString == "zoommtg://example.zoom.us/join?action=join&confno=123456789&pwd=abc123")
        expect(MeetingLink.find(in: ["https://zoom.us/my/melissa"])?.zoomAppURL == nil)
    }
}

// MARK: TimelineTests
do {
    do { // emptyDayHasNoRows
        expect(DayTimeline.rows(meetings: [], now: base).isEmpty)
    }

    do { // nowLineSitsBetweenPastAndUpcoming
        let rows = DayTimeline.rows(meetings: [meeting("a", 0, 30), meeting("b", 42, 90)], now: at(30))
        expect(rows == [
            .meeting(meeting("a", 0, 30), .past),
            .now(at(30)),
            .meeting(meeting("b", 42, 90), .upcoming),
        ])
    }

    do { // showsFreeTimeBetweenMeetings
        let rows = DayTimeline.rows(meetings: [meeting("a", 60, 120), meeting("b", 180, 210)], now: at(50))
        expect(rows == [
            .now(at(50)),
            .meeting(meeting("a", 60, 120), .upcoming),
            .free(start: at(120), minutes: 60),
            .meeting(meeting("b", 180, 210), .upcoming),
        ])
    }

    do { // currentMeetingAndOverlapHideFalseGaps
        let rows = DayTimeline.rows(
            meetings: [meeting("long", 0, 120), meeting("short", 10, 20), meeting("next", 130, 160)],
            now: at(40))
        expect(rows == [
            .meeting(meeting("long", 0, 120), .current),
            .meeting(meeting("short", 10, 20), .past),
            .meeting(meeting("next", 130, 160), .upcoming),
        ])
    }

    do { // freeTimeCountsFromNowNotFromLastMeeting
        let rows = DayTimeline.rows(meetings: [meeting("a", 0, 30), meeting("b", 120, 150)], now: at(75))
        expect(rows.contains(.free(start: at(75), minutes: 45)))
    }
}

// MARK: MenuBarTitleTests
do {
    do { // showsNextMeetingCountdown
        let text = MenuBarTitle.text(meetings: [meeting("Roadmap review", 12, 60)], now: base)
        expect(text == "Roadmap review in 12m")
    }

    do { // roundsUpAndFormatsHours
        expect(MenuBarTitle.text(meetings: [meeting("Sync", 0.5, 30)], now: base) == "Sync in 1m")
        expect(MenuBarTitle.text(meetings: [meeting("Sync", 95, 120)], now: base) == "Sync in 1h 35m")
    }

    do { // fallsBackToCurrentThenNothing
        expect(MenuBarTitle.text(meetings: [meeting("Standup", -5, 10)], now: base) == "Standup now")
        expect(MenuBarTitle.text(meetings: [meeting("Standup", -30, -5)], now: base) == nil)
    }

    do { // shortensLongTitles
        let text = MenuBarTitle.text(meetings: [meeting("Quarterly planning and roadmap alignment review", 5, 60)], now: base)
        expect(text == "Quarterly planning and ro… in 5m")
    }
}

do { // nextMeetingOnAnotherDay
    var utc = Calendar(identifier: .gregorian)
    utc.timeZone = TimeZone(identifier: "UTC")!
    let us = Locale(identifier: "en_US")
    // base is Friday 15 Jan 2027, 08:00 UTC. 26 hours later is Saturday 10:00.
    let text = MenuBarTitle.text(
        meetings: [meeting("Done", -60, -30), meeting("Standup", 26 * 60, 27 * 60)],
        now: base, calendar: utc, locale: us)
    expect(text?.replacingOccurrences(of: "\u{202F}", with: " ") == "Standup Sat 10:00 AM")
    let sameDay = MenuBarTitle.text(meetings: [meeting("Sync", 95, 120)], now: base, calendar: utc, locale: us)
    expect(sameDay == "Sync in 1h 35m")
}

do { // nextUpCard
    var utc = Calendar(identifier: .gregorian)
    utc.timeZone = TimeZone(identifier: "UTC")!
    let a = meeting("A", 0, 60), b = meeting("B", 60, 90), far = meeting("Far", 26 * 60, 27 * 60)
    expect(NextUpFinder.find(meetings: [a, b], now: at(-10), calendar: utc) == NextUp(meeting: a, kind: .upcomingToday))
    expect(NextUpFinder.find(meetings: [a, b], now: at(30), calendar: utc) == NextUp(meeting: a, kind: .current))
    // Two minutes before a back to back meeting, the card hands off to the next one.
    expect(NextUpFinder.find(meetings: [a, b], now: at(58), calendar: utc) == NextUp(meeting: b, kind: .upcomingToday))
    expect(NextUpFinder.find(meetings: [a, far], now: at(70), calendar: utc) == NextUp(meeting: far, kind: .laterDay))
    expect(NextUpFinder.find(meetings: [a], now: at(70), calendar: utc) == nil)
}

print("\(checks - failures) of \(checks) checks passed")
exit(failures == 0 ? 0 : 1)
