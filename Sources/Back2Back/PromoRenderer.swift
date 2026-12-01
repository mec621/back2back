import AVFoundation
import AppKit
import Back2BackCore
import SwiftUI

/// `Back2Back --render-promo <file.mp4>` writes a 5 second overview video.
/// Everything in it is sample data. It never reads the calendar.
@MainActor
enum PromoRenderer {
    static let seconds = 5.0
    static let fps = 30
    static let pixelsWide = 1920
    static let pixelsHigh = 1080
    static let canvas = CGSize(width: 800, height: 450)

    static func render(to url: URL) {
        _ = NSApplication.shared
        try? FileManager.default.removeItem(at: url)

        guard let writer = try? AVAssetWriter(outputURL: url, fileType: .mp4) else {
            print("Could not create \(url.path)")
            return
        }
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: pixelsWide,
            AVVideoHeightKey: pixelsHigh,
            AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 8_000_000],
        ])
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(
            assetWriterInput: input,
            sourcePixelBufferAttributes: [
                kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32ARGB,
                kCVPixelBufferWidthKey as String: pixelsWide,
                kCVPixelBufferHeightKey as String: pixelsHigh,
            ])
        writer.add(input)
        writer.startWriting()
        writer.startSession(atSourceTime: .zero)

        let frames = Int(seconds * Double(fps))
        for frame in 0..<frames {
            let time = Double(frame) / Double(fps)
            let renderer = ImageRenderer(content: PromoStage(time: time))
            renderer.scale = CGFloat(pixelsWide) / canvas.width
            guard let image = renderer.cgImage, let buffer = pixelBuffer(from: image) else { continue }
            while !input.isReadyForMoreMediaData { usleep(2000) }
            adaptor.append(buffer, withPresentationTime: CMTime(value: CMTimeValue(frame), timescale: CMTimeScale(fps)))
        }

        input.markAsFinished()
        let done = DispatchSemaphore(value: 0)
        writer.finishWriting { done.signal() }
        done.wait()
        print(writer.status == .completed ? "Wrote \(url.path)" : "Video failed: \(String(describing: writer.error))")
    }

    private static func pixelBuffer(from image: CGImage) -> CVPixelBuffer? {
        var buffer: CVPixelBuffer?
        CVPixelBufferCreate(kCFAllocatorDefault, pixelsWide, pixelsHigh, kCVPixelFormatType_32ARGB, nil, &buffer)
        guard let buffer else { return nil }
        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
        guard let context = CGContext(
            data: CVPixelBufferGetBaseAddress(buffer),
            width: pixelsWide, height: pixelsHigh, bitsPerComponent: 8,
            bytesPerRow: CVPixelBufferGetBytesPerRow(buffer),
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue) else { return nil }
        context.draw(image, in: CGRect(x: 0, y: 0, width: pixelsWide, height: pixelsHigh))
        return buffer
    }
}

/// One frame of the overview, drawn as a Mac screen: the real menu bar item,
/// the dropdown opening under it, then the banner dropping in before the meeting.
private struct PromoStage: View {
    let time: Double

    private let dropdownOpen = 1.2
    private let dropdownClose = 3.1
    private let bannerIn = 3.4

    private var meetings: [Meeting] {
        let calendar = Calendar.current
        let day = calendar.startOfDay(for: Date())
        func at(_ hour: Int, _ minute: Int) -> Date {
            calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
        }
        let zoom = MeetingLink.find(in: ["https://example.zoom.us/j/123456789"])
        return [
            Meeting(id: "1", title: "Standup", start: at(9, 30), end: at(9, 45), link: zoom),
            Meeting(id: "2", title: "Roadmap review", start: at(11, 0), end: at(12, 0), link: zoom),
            Meeting(id: "3", title: "Design sync", start: at(13, 0), end: at(13, 30), link: zoom),
            Meeting(id: "4", title: "Customer call", start: at(13, 30), end: at(14, 0), link: zoom),
            Meeting(id: "5", title: "Focus block", start: at(16, 0), end: at(17, 0)),
        ]
    }

    private var now: Date {
        meetings[1].start.addingTimeInterval(time < bannerIn - 0.15 ? -12 * 60 : -2 * 60)
    }

    private func smooth(_ value: Double) -> Double {
        let x = min(max(value, 0), 1)
        return x * x * (3 - 2 * x)
    }

    /// 0 outside the window, 1 inside, with a short fade at each edge.
    private func presence(from start: Double, to end: Double, fade: Double = 0.18) -> Double {
        smooth(min((time - start) / fade, (end - time) / fade))
    }

    private var caption: String {
        if time < dropdownOpen { return "Your next meeting, always in the menu bar" }
        if time < bannerIn - 0.15 { return "Click for your day. Join in one click." }
        return "A nudge 2 minutes before every meeting"
    }

    /// Where the pointer is: resting, on the menu bar item, then on the Join button.
    private var pointer: CGPoint {
        let rest = CGPoint(x: 430, y: 250)
        let item = CGPoint(x: 528, y: 13)
        let join = CGPoint(x: 492, y: 50)
        if time < dropdownOpen {
            let t = smooth((time - 0.35) / 0.7)
            return CGPoint(x: rest.x + (item.x - rest.x) * t, y: rest.y + (item.y - rest.y) * t)
        }
        if time < bannerIn + 0.3 { return item }
        let t = smooth((time - bannerIn - 0.3) / 0.7)
        return CGPoint(x: item.x + (join.x - item.x) * t, y: item.y + (join.y - item.y) * t)
    }

    var body: some View {
        let label = MenuBarTitle.text(meetings: meetings, now: now) ?? ""
        let open = presence(from: dropdownOpen, to: dropdownClose, fade: 0.12)
        let banner = presence(from: bannerIn, to: 99, fade: 0.3)
        let clock = now.formatted(date: .omitted, time: .shortened)

        ZStack(alignment: .topLeading) {
            LinearGradient(
                colors: [Color(red: 0.36, green: 0.52, blue: 0.78), Color(red: 0.72, green: 0.62, blue: 0.80), Color(red: 0.96, green: 0.76, blue: 0.62)],
                startPoint: .topLeading, endPoint: .bottomTrailing)

            // A window in the background, so it reads as someone mid-work.
            VStack(alignment: .leading, spacing: 9) {
                HStack(spacing: 6) {
                    Circle().fill(Color(red: 1, green: 0.37, blue: 0.34)).frame(width: 9, height: 9)
                    Circle().fill(Color(red: 1, green: 0.74, blue: 0.18)).frame(width: 9, height: 9)
                    Circle().fill(Color(red: 0.16, green: 0.79, blue: 0.25)).frame(width: 9, height: 9)
                }
                .padding(.bottom, 8)
                ForEach(0..<9, id: \.self) { index in
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Color.black.opacity(index == 0 ? 0.16 : 0.07))
                        .frame(width: [220, 420, 390, 440, 300, 410, 430, 260, 380][index], height: index == 0 ? 12 : 8)
                }
                Spacer()
            }
            .padding(14)
            .frame(width: 520, height: 330, alignment: .topLeading)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color(white: 0.98)))
            .shadow(color: .black.opacity(0.25), radius: 18, y: 8)
            .offset(x: 60, y: 70)

            // Menu bar
            HStack(spacing: 15) {
                Image(systemName: "apple.logo")
                Text("Notes").fontWeight(.bold)
                Text("File"); Text("Edit"); Text("Format"); Text("View"); Text("Window"); Text("Help")
                Spacer()
                HStack(spacing: 4) {
                    Image(systemName: "calendar")
                    Text(label)
                }
                .fixedSize()
                .padding(.horizontal, 7)
                .frame(height: 20)
                .background(RoundedRectangle(cornerRadius: 5).fill(Color.black.opacity(0.12 * open)))
                Image(systemName: "wifi")
                Image(systemName: "battery.75percent")
                Image(systemName: "switch.2")
                Text("Mon Nov 30  \(clock)")
            }
            .font(.system(size: 11.5))
            .foregroundStyle(.black.opacity(0.85))
            .padding(.horizontal, 14)
            .frame(width: PromoRenderer.canvas.width, height: 24)
            .background(Color.white.opacity(0.62))

            // The dropdown, anchored under the menu bar item.
            VStack(alignment: .leading, spacing: 0) {
                HStack {
                    Text("Monday, Nov 30").font(.headline)
                    Spacer()
                    Image(systemName: "gearshape").foregroundStyle(.secondary)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                Divider()
                DayContent(rows: DayTimeline.rows(meetings: meetings, now: now), now: now, colorFor: { _ in .blue }, onJoin: { _ in })
                    .padding(.horizontal, 14)
                    .padding(.vertical, 12)
                Divider()
                HStack {
                    Text("Updated \(clock)")
                    Spacer()
                    Text("Refresh").foregroundStyle(.blue)
                }
                .font(.caption)
                .foregroundStyle(.secondary)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
            }
            .frame(width: 340)
            .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color(white: 0.97)))
            .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(.black.opacity(0.12), lineWidth: 0.5))
            .shadow(color: .black.opacity(0.28), radius: 16, y: 8)
            .scaleEffect(0.96 + 0.04 * open, anchor: .top)
            .opacity(open)
            .offset(x: 330, y: 29)

            // The banner, top center, at its real size.
            BannerContent(meeting: meetings[1], now: now, onJoin: {}, onDismiss: {})
                .shadow(color: .black.opacity(0.28), radius: 12, y: 5)
                .opacity(banner)
                .frame(width: PromoRenderer.canvas.width)
                .offset(y: 30 - (1 - banner) * 44)

            // Caption
            Text(caption)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 16)
                .padding(.vertical, 8)
                .background(Capsule().fill(Color.black.opacity(0.55)))
                .frame(width: PromoRenderer.canvas.width)
                .offset(y: 396)

            // Pointer
            Image(systemName: "cursorarrow")
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(.black)
                .shadow(color: .white, radius: 0.6)
                .shadow(color: .white, radius: 0.6)
                .offset(x: pointer.x, y: pointer.y)
        }
        .frame(width: PromoRenderer.canvas.width, height: PromoRenderer.canvas.height, alignment: .topLeading)
        .clipped()
        .environment(\.colorScheme, .light)
    }
}
