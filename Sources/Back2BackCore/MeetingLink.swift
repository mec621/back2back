import Foundation

/// A video meeting link found in a calendar event.
///
/// Calendar invites are written by other people, so nothing in them is trusted.
/// A link is only accepted when it is https and its host is on the short
/// allowlist below. Anything else in an invite is ignored and never opened.
public struct MeetingLink: Equatable, Sendable {
    public enum Service: String, Sendable, CaseIterable {
        case zoom = "Zoom"
        case meet = "Google Meet"
        case teams = "Teams"
    }

    public let service: Service
    public let url: URL

    public init(service: Service, url: URL) {
        self.service = service
        self.url = url
    }

    /// Finds the best meeting link across an event's text fields.
    /// Zoom wins over Google Meet, which wins over Teams.
    public static func find(in texts: [String?]) -> MeetingLink? {
        var found: [Service: URL] = [:]
        for text in texts {
            guard let text, !text.isEmpty else { continue }
            for url in urls(in: text) {
                guard let service = service(for: url), found[service] == nil else { continue }
                found[service] = url
            }
        }
        for service in Service.allCases {
            if let url = found[service] { return MeetingLink(service: service, url: url) }
        }
        return nil
    }

    /// Which service a URL belongs to, or nil if it is not an allowed meeting link.
    public static func service(for url: URL) -> Service? {
        guard url.scheme?.lowercased() == "https",
              url.user == nil, url.password == nil,
              let host = url.host?.lowercased() else { return nil }
        let path = url.path

        if isHost(host, "zoom.us") || isHost(host, "zoomgov.com") {
            let prefixes = ["/j/", "/my/", "/w/", "/s/"]
            return prefixes.contains(where: { path.hasPrefix($0) }) ? .zoom : nil
        }
        if host == "meet.google.com" {
            return path.count > 1 ? .meet : nil
        }
        if host == "teams.microsoft.com" || host == "teams.live.com" {
            return path.hasPrefix("/l/meetup-join") || path.hasPrefix("/meet/") ? .teams : nil
        }
        return nil
    }

    /// A link that opens the Zoom app directly, skipping the browser tab.
    /// Only built for standard "/j/<meeting id>" links.
    public var zoomAppURL: URL? {
        guard service == .zoom, let host = url.host else { return nil }
        let parts = url.path.split(separator: "/")
        guard parts.count == 2, parts[0] == "j" else { return nil }
        let meetingID = String(parts[1])
        guard !meetingID.isEmpty, meetingID.allSatisfy(\.isNumber) else { return nil }

        var components = URLComponents()
        components.scheme = "zoommtg"
        components.host = host
        components.path = "/join"
        var items = [
            URLQueryItem(name: "action", value: "join"),
            URLQueryItem(name: "confno", value: meetingID),
        ]
        let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        if let pwd = query.first(where: { $0.name == "pwd" })?.value, !pwd.isEmpty {
            items.append(URLQueryItem(name: "pwd", value: pwd))
        }
        components.queryItems = items
        return components.url
    }

    // MARK: - Private

    private static func isHost(_ host: String, _ domain: String) -> Bool {
        host == domain || host.hasSuffix("." + domain)
    }

    private static func urls(in text: String) -> [URL] {
        guard let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue) else {
            return []
        }
        let range = NSRange(text.startIndex..., in: text)
        return detector.matches(in: text, options: [], range: range).compactMap { match in
            guard let url = match.url else { return nil }
            return unwrapGoogleRedirect(url)
        }
    }

    /// Google Calendar sometimes wraps links as google.com/url?q=<real link>.
    private static func unwrapGoogleRedirect(_ url: URL) -> URL {
        guard url.host?.lowercased() == "www.google.com", url.path == "/url",
              let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems,
              let target = items.first(where: { $0.name == "q" })?.value,
              let inner = URL(string: target) else { return url }
        return inner
    }
}
