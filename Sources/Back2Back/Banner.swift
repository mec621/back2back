import AppKit
import Back2BackCore
import SwiftUI

/// The banner that slides in at the top of the screen before a meeting.
/// It floats above other windows but never takes keyboard focus, so it will not
/// interrupt typing or swallow a keystroke meant for another app.
@MainActor
final class BannerController {
    private var panel: NSPanel?
    private var meetingID: String?

    func show(meeting: Meeting, model: AppModel) {
        close()

        let view = BannerView(
            meeting: meeting,
            onJoin: { [weak model] in model?.join(meeting) },
            onDismiss: { [weak model] in model?.dismissBanner(for: meeting) }
        ).environmentObject(model)

        let hosting = NSHostingView(rootView: view)
        let size = NSSize(width: 560, height: 60)

        let panel = NSPanel(
            contentRect: NSRect(origin: .zero, size: size),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false)
        panel.contentView = hosting
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.level = .statusBar
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        panel.hidesOnDeactivate = false
        panel.isReleasedWhenClosed = false

        let screen = NSScreen.main ?? NSScreen.screens.first
        if let frame = screen?.visibleFrame {
            panel.setFrameOrigin(NSPoint(x: frame.midX - size.width / 2, y: frame.maxY - size.height - 10))
        }
        panel.orderFrontRegardless()

        self.panel = panel
        self.meetingID = meeting.id
    }

    func dismiss(meetingID: String) {
        if self.meetingID == meetingID { close() }
    }

    /// Takes the banner down five minutes after the meeting starts, or if the
    /// meeting was moved or cancelled while the banner was up.
    func dismissIfStale(now: Date, meetings: [Meeting]) {
        guard let meetingID else { return }
        guard let meeting = meetings.first(where: { $0.id == meetingID }) else {
            close()
            return
        }
        if now > meeting.start.addingTimeInterval(5 * 60) { close() }
    }

    private func close() {
        panel?.close()
        panel = nil
        meetingID = nil
    }
}

struct BannerView: View {
    @EnvironmentObject private var model: AppModel
    let meeting: Meeting
    let onJoin: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        BannerContent(meeting: meeting, now: model.now, onJoin: onJoin, onDismiss: onDismiss)
    }
}

struct BannerContent: View {
    let meeting: Meeting
    let now: Date
    let onJoin: () -> Void
    let onDismiss: () -> Void

    private var timing: String {
        let minutes = ShortDuration.minutesUntil(meeting.start, from: now)
        if minutes > 0 { return "in \(minutes) min" }
        if minutes > -1 { return "starting now" }
        return "started \(-minutes) min ago"
    }

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: "video.fill")
                .foregroundStyle(.secondary)
            Text(meeting.title)
                .fontWeight(.semibold)
                .lineLimit(1)
            Text(timing)
                .foregroundStyle(.secondary)
                .fixedSize()
            Spacer(minLength: 8)
            if let link = meeting.link {
                Button("Join \(link.service.rawValue)", action: onJoin)
                    .buttonStyle(.borderedProminent)
            }
            Button(action: onDismiss) {
                Image(systemName: "xmark")
            }
            .buttonStyle(.plain)
            .foregroundStyle(.secondary)
            .accessibilityLabel("Dismiss")
        }
        .padding(.horizontal, 16)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(Color(nsColor: .windowBackgroundColor)))
        .overlay(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .strokeBorder(Color(nsColor: .separatorColor), lineWidth: 0.5))
    }
}
