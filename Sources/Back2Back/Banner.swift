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
        let size = hosting.fittingSize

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
            panel.setFrameOrigin(NSPoint(x: frame.midX - size.width / 2, y: frame.maxY - size.height - 6))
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
        HStack(spacing: 8) {
            Image(systemName: "calendar")
                .foregroundStyle(.white.opacity(0.7))
            Text(meeting.title)
                .fontWeight(.semibold)
                .lineLimit(1)
                .frame(maxWidth: 220, alignment: .leading)
                .fixedSize()
            Text(timing)
                .foregroundStyle(.white.opacity(0.7))
                .fixedSize()
            if let link = meeting.link {
                Button("Join \(link.service.rawValue)", action: onJoin)
                    .buttonStyle(JoinButtonStyle())
                    .padding(.leading, 2)
            }
            Button(action: onDismiss) {
                Image(systemName: "xmark")
                    .font(.system(size: 10, weight: .semibold))
            }
            .buttonStyle(.plain)
            .foregroundStyle(.white.opacity(0.6))
            .accessibilityLabel("Dismiss")
        }
        .font(.system(size: 12))
        .foregroundStyle(.white)
        .padding(.leading, 13)
        .padding(.trailing, 11)
        .frame(height: 38)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Brand.graphite))
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(.white.opacity(0.12), lineWidth: 0.5))
    }
}

/// White rounded rectangle with dark text. Drawn by hand because the system
/// prominent style turns gray whenever Back2Back is not the active app.
struct JoinButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(Brand.ink)
            .padding(.horizontal, 10)
            .frame(height: 24)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(Color.white.opacity(configuration.isPressed ? 0.75 : 1)))
            .contentShape(Rectangle())
    }
}
