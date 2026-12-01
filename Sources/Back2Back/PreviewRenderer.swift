import AppKit
import Back2BackCore
import SwiftUI

/// Draws the day view and the banner with made-up meetings and saves them as PNGs.
@MainActor
enum PreviewRenderer {
    static func render(to folder: URL) {
        _ = NSApplication.shared
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)

        let calendar = Calendar.current
        let day = calendar.startOfDay(for: Date())
        func at(_ hour: Int, _ minute: Int) -> Date {
            calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
        }
        let zoom = MeetingLink.find(in: ["https://example.zoom.us/j/123456789"])
        let meet = MeetingLink.find(in: ["https://meet.google.com/abc-defg-hij"])
        let meetings = [
            Meeting(id: "1", title: "Standup", start: at(9, 30), end: at(9, 45), link: zoom),
            Meeting(id: "2", title: "Roadmap review", start: at(11, 0), end: at(12, 0), link: zoom),
            Meeting(id: "3", title: "Design sync", start: at(13, 0), end: at(13, 30), link: meet),
            Meeting(id: "4", title: "Customer call with a very long name that truncates", start: at(13, 30), end: at(14, 0), link: zoom),
            Meeting(id: "5", title: "Focus block", start: at(16, 0), end: at(17, 0)),
        ]
        let now = at(10, 48)

        func dayView(now: Date) -> some View {
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    VStack(alignment: .leading, spacing: 1) {
                        Text("Today").font(.system(size: 17, weight: .semibold))
                        Text(now.formatted(.dateTime.weekday(.wide).month(.wide).day()))
                            .font(.system(size: 11))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: "ellipsis.circle")
                        .font(.system(size: 15))
                        .foregroundStyle(.secondary)
                }
                .padding(.leading, 16)
                .padding(.trailing, 12)
                .padding(.top, 14)
                .padding(.bottom, 6)
                DayContent(rows: DayTimeline.rows(meetings: meetings, now: now), now: now, colorFor: { _ in .blue }, onJoin: { _ in })
                    .padding(.horizontal, 8)
                    .padding(.top, 4)
                    .padding(.bottom, 10)
            }
            .frame(width: 340)
            .background(Color(nsColor: .windowBackgroundColor))
        }

        let banner = BannerContent(
            meeting: meetings[1], now: at(10, 58), onJoin: {}, onDismiss: {})
            .padding(12)

        let stages: [(String, SetupStage)] = [
            ("setup-add-calendar", .needsAccount),
            ("setup-welcome", .needsAccess),
            ("setup-ready", .ready(accounts: ["you@work.com", "Personal"])),
        ]
        for (name, stage) in stages {
            save(SetupHero(stage: stage, primary: {}, addAccount: {}), to: folder.appendingPathComponent("\(name).png"))
        }
        save(AppIconView(size: 256).padding(24), to: folder.appendingPathComponent("icon.png"))
        save(dayView(now: now), to: folder.appendingPathComponent("day.png"))
        save(dayView(now: at(11, 41)), to: folder.appendingPathComponent("day-in-meeting.png"))
        save(banner, to: folder.appendingPathComponent("banner.png"))
    }

    private static func save(_ view: some View, to url: URL) {
        let renderer = ImageRenderer(content: view)
        renderer.scale = 2
        guard let image = renderer.nsImage,
              let tiff = image.tiffRepresentation,
              let bitmap = NSBitmapImageRep(data: tiff),
              let png = bitmap.representation(using: .png, properties: [:]) else {
            print("Could not render \(url.lastPathComponent)")
            return
        }
        try? png.write(to: url)
        print("Wrote \(url.path)")
    }
}
