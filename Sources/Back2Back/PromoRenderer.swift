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
    static let pixels = 1080
    static let canvas: CGFloat = 450

    static func render(to url: URL) {
        _ = NSApplication.shared
        try? FileManager.default.removeItem(at: url)

        guard let writer = try? AVAssetWriter(outputURL: url, fileType: .mp4) else {
            print("Could not create \(url.path)")
            return
        }
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: pixels,
            AVVideoHeightKey: pixels,
            AVVideoCompressionPropertiesKey: [AVVideoAverageBitRateKey: 6_000_000],
        ])
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(
            assetWriterInput: input,
            sourcePixelBufferAttributes: [
                kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32ARGB,
                kCVPixelBufferWidthKey as String: pixels,
                kCVPixelBufferHeightKey as String: pixels,
            ])
        writer.add(input)
        writer.startWriting()
        writer.startSession(atSourceTime: .zero)

        let frames = Int(seconds * Double(fps))
        for frame in 0..<frames {
            let time = Double(frame) / Double(fps)
            let renderer = ImageRenderer(content: PromoStage(time: time))
            renderer.scale = CGFloat(pixels) / canvas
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
        CVPixelBufferCreate(kCFAllocatorDefault, pixels, pixels, kCVPixelFormatType_32ARGB, nil, &buffer)
        guard let buffer else { return nil }
        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
        guard let context = CGContext(
            data: CVPixelBufferGetBaseAddress(buffer),
            width: pixels, height: pixels, bitsPerComponent: 8,
            bytesPerRow: CVPixelBufferGetBytesPerRow(buffer),
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue) else { return nil }
        context.draw(image, in: CGRect(x: 0, y: 0, width: pixels, height: pixels))
        return buffer
    }
}

/// One frame of the overview: menu bar item, then the day timeline, then the banner.
private struct PromoStage: View {
    let time: Double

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
        let start = meetings[1].start
        return start.addingTimeInterval(time < 3.2 ? -12 * 60 : -2 * 60)
    }

    /// 0 outside the window, 1 inside, with a short fade at each edge.
    private func presence(from start: Double, to end: Double, fade: Double = 0.25) -> Double {
        let fadeIn = min(max((time - start) / fade, 0), 1)
        let fadeOut = min(max((end - time) / fade, 0), 1)
        let value = min(fadeIn, fadeOut)
        return value * value * (3 - 2 * value)
    }

    private var caption: String {
        if time < 1.4 { return "Your next meeting, always in the menu bar" }
        if time < 3.2 { return "Your day as a timeline. Join in one click." }
        return "A nudge 2 minutes before every meeting"
    }

    private var captionOpacity: Double {
        max(presence(from: 0.0, to: 1.4, fade: 0.2), presence(from: 1.4, to: 3.2, fade: 0.2), presence(from: 3.2, to: 9, fade: 0.2))
    }

    var body: some View {
        let label = MenuBarTitle.text(meetings: meetings, now: now) ?? ""
        let menu = presence(from: -1, to: 1.4)
        let day = presence(from: 1.4, to: 3.2)
        let banner = presence(from: 3.2, to: 9)

        ZStack {
            Color(red: 0.95, green: 0.94, blue: 0.92)

            VStack(spacing: 0) {
                HStack(spacing: 14) {
                    Text("Back2Back").fontWeight(.semibold)
                    Spacer()
                    HStack(spacing: 4) {
                        Image(systemName: "calendar")
                        Text(label)
                    }
                    Text(now.formatted(date: .omitted, time: .shortened))
                }
                .font(.system(size: 11))
                .padding(.horizontal, 14)
                .frame(height: 26)
                .background(Color.white.opacity(0.7))
                Spacer()
            }

            HStack(spacing: 8) {
                Image(systemName: "calendar")
                Text(label)
            }
            .font(.system(size: 22, weight: .medium))
            .padding(.horizontal, 18)
            .padding(.vertical, 12)
            .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(.white))
            .shadow(color: .black.opacity(0.08), radius: 10, y: 3)
            .opacity(menu)
            .offset(y: -20 - (1 - menu) * 12)

            DayContent(rows: DayTimeline.rows(meetings: meetings, now: now), colorFor: { _ in .blue }, onJoin: { _ in })
                .padding(14)
                .frame(width: 340)
                .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(.white))
                .shadow(color: .black.opacity(0.1), radius: 14, y: 4)
                .opacity(day)
                .offset(y: -22 + (1 - day) * 12)

            BannerContent(meeting: meetings[1], now: now, onJoin: {}, onDismiss: {})
                .shadow(color: .black.opacity(0.12), radius: 10, y: 3)
                .scaleEffect(1.3)
                .opacity(banner)
                .offset(y: -20 - (1 - banner) * 40)

            VStack {
                Spacer()
                Text(caption)
                    .font(.system(size: 19, weight: .semibold))
                    .foregroundStyle(Color(white: 0.15))
                    .opacity(captionOpacity)
                Text("Free and open source for Mac")
                    .font(.system(size: 12))
                    .foregroundStyle(Color(white: 0.45))
                    .padding(.top, 4)
                    .padding(.bottom, 36)
            }
        }
        .frame(width: PromoRenderer.canvas, height: PromoRenderer.canvas)
        .environment(\.colorScheme, .light)
    }
}
