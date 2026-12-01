import AppKit
import Back2BackCore
import EventKit
import ServiceManagement
import SwiftUI

struct CalendarInfo: Identifiable, Equatable {
    let id: String
    let title: String
    let color: Color
}

/// One account connected to this Mac (a Google account, iCloud, Exchange and so on).
struct CalendarAccount: Identifiable, Equatable {
    let id: String
    let title: String
    /// False for "On My Mac", Birthdays and subscribed calendars.
    let isRemote: Bool
    let calendars: [CalendarInfo]
}

/// Reads today's meetings from the Mac's own calendar database (EventKit).
///
/// Back2Back never signs in to Google itself and holds no passwords or tokens.
/// macOS owns the account connection; this app only gets read access to events,
/// and only after the user allows it.
@MainActor
final class AppModel: ObservableObject {
    static let shared = AppModel()

    @Published private(set) var access: EKAuthorizationStatus = EKEventStore.authorizationStatus(for: .event)
    /// Today's meetings, for the timeline.
    @Published private(set) var meetings: [Meeting] = []
    /// Meetings on the following days, so the menu bar can always show what is next.
    @Published private(set) var laterMeetings: [Meeting] = []
    @Published private(set) var lastLoaded: Date?
    @Published private(set) var accounts: [CalendarAccount] = []
    @Published private(set) var now = Date()
    @Published private(set) var launchAtLogin = SMAppService.mainApp.status == .enabled

    @Published var leadMinutes: Int {
        didSet { defaults.set(leadMinutes, forKey: Keys.leadMinutes) }
    }
    @Published private(set) var hiddenCalendarIDs: Set<String>

    private enum Keys {
        static let leadMinutes = "leadMinutes"
        static let hiddenCalendars = "hiddenCalendarIDs"
        static let finishedWelcome = "finishedWelcome"
    }

    private let store = EKEventStore()
    private let defaults = UserDefaults.standard
    private let banner = BannerController()
    private var timer: Timer?
    private var loadedDay: Date?
    private var alertedMeetingIDs: Set<String> = []
    private var started = false

    private init() {
        let saved = defaults.integer(forKey: Keys.leadMinutes)
        leadMinutes = saved == 0 ? 2 : saved
        hiddenCalendarIDs = Set(defaults.stringArray(forKey: Keys.hiddenCalendars) ?? [])
    }

    // MARK: - Derived

    var hasAccess: Bool { access == .fullAccess }
    /// Accounts that sync from somewhere, like Google, iCloud or Exchange.
    var connectedAccounts: [CalendarAccount] { accounts.filter(\.isRemote) }
    /// True until calendar access is allowed and at least one account is on this Mac.
    var needsSetup: Bool { !hasAccess || connectedAccounts.isEmpty }
    var menuBarTitle: String? {
        needsSetup ? "Connect calendar" : MenuBarTitle.text(meetings: meetings + laterMeetings, now: now)
    }
    var nextUp: NextUp? { NextUpFinder.find(meetings: meetings + laterMeetings, now: now) }
    var rows: [TimelineRow] { DayTimeline.rows(meetings: meetings, now: now) }

    func color(forCalendar id: String) -> Color {
        for account in accounts {
            if let calendar = account.calendars.first(where: { $0.id == id }) { return calendar.color }
        }
        return .accentColor
    }

    // MARK: - Lifecycle

    func start() {
        guard !started else { return }
        started = true

        NotificationCenter.default.addObserver(
            forName: .EKEventStoreChanged, object: store, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.reload() }
        }
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification, object: nil, queue: .main
        ) { [weak self] _ in
            Task { @MainActor in self?.tick(forceReload: true) }
        }

        let timer = Timer(timeInterval: 15, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.tick() }
        }
        timer.tolerance = 2
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer

        reload()

        // A menu bar app has no window, so on first launch go straight to the macOS
        // permission prompt. A setup window only appears if something is still missing.
        if access == .notDetermined {
            requestAccess()
        } else if needsSetup {
            showWelcome()
        }
    }

    func showWelcome() {
        WelcomeWindowController.shared.show(model: self)
    }

    func finishWelcome() {
        defaults.set(true, forKey: Keys.finishedWelcome)
        WelcomeWindowController.shared.close()
    }

    func requestAccess() {
        Task {
            _ = try? await store.requestFullAccessToEvents()
            access = EKEventStore.authorizationStatus(for: .event)
            reload()
            if needsSetup {
                showWelcome()
            } else if !defaults.bool(forKey: Keys.finishedWelcome) {
                // First run with calendars already on this Mac: show them once.
                defaults.set(true, forKey: Keys.finishedWelcome)
                showSettings()
            }
        }
    }

    // MARK: - Settings

    func isCalendarShown(_ id: String) -> Bool { !hiddenCalendarIDs.contains(id) }

    func setCalendar(_ id: String, shown: Bool) {
        if shown { hiddenCalendarIDs.remove(id) } else { hiddenCalendarIDs.insert(id) }
        defaults.set(Array(hiddenCalendarIDs), forKey: Keys.hiddenCalendars)
        reload()
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
        } catch {
            NSLog("Back2Back: could not change launch at login: \(error.localizedDescription)")
        }
        launchAtLogin = SMAppService.mainApp.status == .enabled
    }

    // MARK: - Actions

    func join(_ meeting: Meeting) {
        guard let link = meeting.link else { return }
        banner.dismiss(meetingID: meeting.id)
        // Prefer the Zoom app when it is installed, otherwise open the https link.
        if let appURL = link.zoomAppURL, NSWorkspace.shared.urlForApplication(toOpen: appURL) != nil {
            NSWorkspace.shared.open(appURL)
        } else {
            NSWorkspace.shared.open(link.url)
        }
    }

    func dismissBanner(for meeting: Meeting) {
        banner.dismiss(meetingID: meeting.id)
    }

    func openInternetAccounts() {
        openSystemSettings("x-apple.systempreferences:com.apple.Internet-Accounts-Settings.extension")
    }

    func openCalendarPrivacy() {
        openSystemSettings("x-apple.systempreferences:com.apple.preference.security?Privacy_Calendars")
    }

    func showSettings() {
        SettingsWindowController.shared.show(model: self)
    }

    private func openSystemSettings(_ string: String) {
        if let url = URL(string: string) { NSWorkspace.shared.open(url) }
    }

    // MARK: - Loading

    private var ticks = 0

    /// Runs every 15 seconds to keep the countdown and banner current.
    /// Once a minute it also asks macOS to sync with Google and re-reads the calendar,
    /// so a meeting added a few minutes out still shows up in time.
    private func tick(forceReload: Bool = false) {
        now = Date()
        access = EKEventStore.authorizationStatus(for: .event)
        ticks += 1
        let today = Calendar.current.startOfDay(for: now)
        if forceReload || loadedDay != today || ticks % 4 == 0 {
            syncNow()
        } else {
            updateBanner()
        }
    }

    /// Asks macOS to fetch the latest from every calendar account, then re-reads.
    /// When new events arrive, macOS notifies the app and it re-reads again.
    func syncNow() {
        if hasAccess { store.refreshSourcesIfNecessary() }
        reload()
    }

    func reload() {
        now = Date()
        access = EKEventStore.authorizationStatus(for: .event)
        guard hasAccess else {
            meetings = []
            laterMeetings = []
            accounts = []
            return
        }

        let all = store.calendars(for: .event)
        accounts = Dictionary(grouping: all, by: { $0.source.sourceIdentifier })
            .map { id, calendars in
                CalendarAccount(
                    id: id,
                    title: calendars.first?.source.title ?? "Account",
                    isRemote: calendars.first.map { Self.isRemote($0.source.sourceType) } ?? false,
                    calendars: calendars
                        .map { CalendarInfo(id: $0.calendarIdentifier, title: $0.title, color: Color(cgColor: $0.cgColor)) }
                        .sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending })
            }
            .sorted { $0.title.localizedCaseInsensitiveCompare($1.title) == .orderedAscending }

        let dayStart = Calendar.current.startOfDay(for: now)
        loadedDay = dayStart
        if alertedDay != dayStart {
            alertedDay = dayStart
            alertedMeetingIDs = []
        }

        let shown = all.filter { !hiddenCalendarIDs.contains($0.calendarIdentifier) }
        guard !shown.isEmpty,
              let dayEnd = Calendar.current.date(byAdding: .day, value: 1, to: dayStart),
              let lookAheadEnd = Calendar.current.date(byAdding: .day, value: 8, to: dayStart) else {
            meetings = []
            laterMeetings = []
            updateBanner()
            return
        }

        let predicate = store.predicateForEvents(withStart: dayStart, end: lookAheadEnd, calendars: shown)
        let loaded = store.events(matching: predicate)
            .filter { event in
                guard !event.isAllDay, event.status != .canceled else { return false }
                let me = event.attendees?.first(where: { $0.isCurrentUser })
                return me?.participantStatus != .declined
            }
            .map { event in
                let title = (event.title ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                return Meeting(
                    id: "\(event.eventIdentifier ?? UUID().uuidString)-\(Int(event.startDate.timeIntervalSince1970))",
                    title: title.isEmpty ? "(No title)" : title,
                    start: event.startDate,
                    end: event.endDate,
                    calendarID: event.calendar.calendarIdentifier,
                    link: MeetingLink.find(in: [event.location, event.url?.absoluteString, event.notes]))
            }
            .sorted { $0.start < $1.start }

        meetings = loaded.filter { $0.start < dayEnd }
        laterMeetings = loaded.filter { $0.start >= dayEnd }
        lastLoaded = now
        updateBanner()
    }

    private var alertedDay: Date?

    private static func isRemote(_ type: EKSourceType) -> Bool {
        switch type {
        case .local, .birthdays, .subscribed: return false
        default: return true
        }
    }

    // MARK: - Banner

    /// Shows the banner once per meeting, from `leadMinutes` before the start
    /// until one minute after. Waking from sleep inside that window still shows it.
    private func updateBanner() {
        let lead = TimeInterval(leadMinutes * 60)
        for meeting in meetings + laterMeetings where !alertedMeetingIDs.contains(meeting.id) {
            let opens = meeting.start.addingTimeInterval(-lead)
            let closes = meeting.start.addingTimeInterval(60)
            if now >= opens && now < closes {
                alertedMeetingIDs.insert(meeting.id)
                banner.show(meeting: meeting, model: self)
            }
        }
        banner.dismissIfStale(now: now, meetings: meetings + laterMeetings)
    }
}
