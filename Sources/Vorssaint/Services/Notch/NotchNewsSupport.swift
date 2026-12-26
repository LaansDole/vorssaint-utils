// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// One headline, from Hacker News or from a feed the person added.
struct NotchNewsItem: Equatable, Identifiable {
    let title: String
    let link: URL
    /// The feed's own name, or its host when it gives none.
    let source: String
    let date: Date?
    var points: Int? = nil
    var comments: Int? = nil
    /// Where the story is discussed, for Hacker News.
    var discussion: URL? = nil

    var id: String { link.absoluteString }
}

/// Where headlines are read from.
enum NotchNewsSource: Hashable {
    case hackerNews(minPoints: Int)
    case feed(URL)

    var url: URL {
        switch self {
        case .hackerNews(let minPoints): return NotchNewsSupport.hackerNewsURL(minPoints: minPoints)
        case .feed(let url): return url
        }
    }

    /// What a failure names: "Couldn't load example.com".
    var host: String {
        switch self {
        case .hackerNews: return NotchNewsSupport.hackerNewsName
        case .feed(let url): return url.host ?? url.absoluteString
        }
    }

    var isHackerNews: Bool {
        if case .hackerNews = self { return true }
        return false
    }
}

/// The feed addresses typed in Settings, one per line, sorted into the ones
/// that are read and the lines that are not.
struct NotchNewsFeedList: Equatable {
    var urls: [URL] = []
    /// Lines that are not an https address, as typed.
    var rejected: [String] = []
    /// Valid addresses past the limit, which are not read.
    var overLimit = 0
}

enum NotchNewsSupport {
    static let hackerNewsName = "Hacker News"
    static let maxFeeds = 10
    static let maxItems = 30
    /// More of a title than two lines of the widest page can show.
    static let maxTitle = 300
    static let minPointsRange = 10...1000
    static let minPointsStep = 10
    static let defaultMinPoints = 100
    static let bodyLimit = 2 * 1024 * 1024
    static let requestTimeout: TimeInterval = 15
    /// How often headlines are read again while the page is among the island's.
    static let refreshInterval: TimeInterval = 15 * 60
    /// Opening the page reads again only when the last reading is older.
    static let appearInterval: TimeInterval = 60
    /// The refresh button does nothing sooner than this after a reading.
    static let manualInterval: TimeInterval = 10
    /// How long the sources must stay as they are before they are read again:
    /// an address typed or a stepper held changes them many times over.
    static let settleInterval: TimeInterval = 2

    // MARK: Sources

    /// Only https addresses with a host are read; the same address twice
    /// counts once, and only the first `maxFeeds` are kept.
    static func feeds(from text: String) -> NotchNewsFeedList {
        var list = NotchNewsFeedList()
        var seen = Set<String>()
        for line in text.components(separatedBy: .newlines) {
            let entry = line.trimmingCharacters(in: .whitespaces)
            guard !entry.isEmpty else { continue }
            guard let url = feedURL(entry) else {
                if seen.insert(entry).inserted { list.rejected.append(entry) }
                continue
            }
            guard seen.insert(url.absoluteString).inserted else { continue }
            if list.urls.count < maxFeeds { list.urls.append(url) } else { list.overLimit += 1 }
        }
        return list
    }

    static func feedURL(_ entry: String) -> URL? {
        guard entry.rangeOfCharacter(from: .whitespacesAndNewlines) == nil,
              var components = URLComponents(string: entry),
              components.scheme?.lowercased() == "https",
              let host = components.host, !host.isEmpty,
              components.user == nil, components.password == nil
        else { return nil }
        // The same feed typed with another case is still the same feed.
        components.scheme = "https"
        components.host = host.lowercased()
        components.fragment = nil
        return components.url
    }

    static func clampedMinPoints(_ value: Int) -> Int {
        min(minPointsRange.upperBound, max(minPointsRange.lowerBound, value))
    }

    static func hackerNewsURL(minPoints: Int) -> URL {
        URL(string: "https://hn.algolia.com/api/v1/search?tags=front_page&numericFilters=points%3E%3D"
            + "\(clampedMinPoints(minPoints))&hitsPerPage=\(maxItems)")!
    }

    static func hackerNewsDiscussion(id: String) -> URL? {
        guard !id.isEmpty, id.allSatisfy(\.isASCII), id.allSatisfy(\.isNumber) else { return nil }
        return URL(string: "https://news.ycombinator.com/item?id=\(id)")
    }

    /// Installed, with the island on and the page among its sections.
    static func isEnabled(in defaults: UserDefaults = .standard) -> Bool {
        NotchSupport.isEnabled(in: defaults) && AppFeature.notchNews.isAvailable(in: defaults)
            && NotchSupport.modules(in: defaults).contains(.news)
    }

    /// Hacker News first when it is on, then the feeds as typed.
    static func sources(in defaults: UserDefaults = .standard) -> [NotchNewsSource] {
        guard isEnabled(in: defaults) else { return [] }
        var sources: [NotchNewsSource] = []
        if defaults.bool(forKey: DefaultsKey.notchNewsHackerNews) {
            sources.append(.hackerNews(minPoints: defaults.integer(forKey: DefaultsKey.notchNewsHackerNewsMinPoints)))
        }
        return sources + feeds(from: defaults.string(forKey: DefaultsKey.notchNewsFeeds) ?? "").urls.map { .feed($0) }
    }

    // MARK: Network rules

    /// A headline opens in the browser only as a web page.
    static func allowsLink(_ url: URL) -> Bool {
        let scheme = url.scheme?.lowercased()
        return (scheme == "https" || scheme == "http") && url.host?.isEmpty == false
    }

    /// Requests and every redirect stay on https.
    static func allowsRequest(to url: URL?) -> Bool {
        url?.scheme?.lowercased() == "https" && url?.host?.isEmpty == false
    }

    /// Whether a reading is due: never read, or read longer ago than `interval`.
    static func isDue(last: Date?, now: Date, interval: TimeInterval) -> Bool {
        guard let last else { return true }
        let elapsed = now.timeIntervalSince(last)
        // A clock set back must not hold the next reading off.
        return elapsed < 0 || elapsed >= interval
    }

    // MARK: Reading

    static func items(from data: Data, source: NotchNewsSource) -> [NotchNewsItem]? {
        switch source {
        case .hackerNews: return hackerNewsItems(from: data)
        case .feed(let url): return feedItems(from: data, feed: url)
        }
    }

    private struct HackerNewsResponse: Decodable {
        struct Hit: Decodable {
            let objectID: String
            let title: String?
            let url: String?
            let points: Int?
            let num_comments: Int?
            let created_at_i: Double?
        }
        let hits: [Hit]
    }

    /// nil when the answer is not the search's JSON at all.
    static func hackerNewsItems(from data: Data) -> [NotchNewsItem]? {
        guard let response = try? JSONDecoder().decode(HackerNewsResponse.self, from: data) else { return nil }
        return response.hits.compactMap { hit in
            guard let discussion = hackerNewsDiscussion(id: hit.objectID),
                  let title = hit.title.map(cleaned), !title.isEmpty else { return nil }
            return NotchNewsItem(title: title, link: hit.url.flatMap { webURL($0) } ?? discussion,
                                 source: hackerNewsName,
                                 date: hit.created_at_i.map { Date(timeIntervalSince1970: $0) },
                                 points: hit.points, comments: hit.num_comments, discussion: discussion)
        }
    }

    /// RSS 2.0 or Atom. nil when the document is neither.
    static func feedItems(from data: Data, feed: URL) -> [NotchNewsItem]? {
        let reader = FeedReader(feed: feed)
        let parser = XMLParser(data: data)
        parser.delegate = reader
        parser.shouldResolveExternalEntities = false
        // A feed cut off or broken partway still gives the entries before it.
        parser.parse()
        guard reader.recognized else { return nil }
        let name = cleaned(reader.feedTitle)
        let source = name.isEmpty ? (feed.host ?? feed.absoluteString) : name
        return reader.entries.prefix(maxItems).compactMap { entry in
            let title = cleaned(entry.title)
            guard !title.isEmpty, let link = webURL(entry.link, relativeTo: feed) else { return nil }
            return NotchNewsItem(title: title, link: link, source: source, date: date(from: entry.date))
        }
    }

    /// Only web pages are opened: a feed cannot hand the browser a file or
    /// another app's address.
    static func webURL(_ text: String, relativeTo base: URL? = nil) -> URL? {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let url = URL(string: trimmed, relativeTo: base)?.absoluteURL,
              let scheme = url.scheme?.lowercased(), scheme == "https" || scheme == "http",
              url.host?.isEmpty == false else { return nil }
        return url
    }

    /// One line of plain text, whatever spacing or hidden characters the feed
    /// used, no longer than a row can show.
    static func cleaned(_ text: String) -> String {
        let readable = String(String.UnicodeScalarView(text.unicodeScalars.filter { !isHidden($0) }))
        let line = readable.components(separatedBy: .whitespacesAndNewlines).filter { !$0.isEmpty }.joined(separator: " ")
        return String(String.UnicodeScalarView(line.unicodeScalars.prefix(maxTitle)))
    }

    /// A control character that is not spacing, or a mark that turns the text
    /// after it around: it would reorder the points and age beside a title.
    private static func isHidden(_ scalar: Unicode.Scalar) -> Bool {
        switch scalar.value {
        case 0x09...0x0D, 0x85: return false
        case 0..<0x20, 0x7F..<0xA0, 0x202A...0x202E, 0x2066...0x2069: return true
        default: return false
        }
    }

    // MARK: Dates

    private static let rfc822Formats = ["EEE, dd MMM yyyy HH:mm:ss Z", "dd MMM yyyy HH:mm:ss Z",
                                        "EEE, dd MMM yyyy HH:mm Z", "dd MMM yyyy HH:mm Z",
                                        "EEE, dd MMM yyyy HH:mm:ss zzz", "dd MMM yyyy HH:mm:ss zzz"]

    /// RSS dates (RFC 822) and Atom dates (ISO 8601), with or without
    /// fractions of a second.
    static func date(from text: String) -> Date? {
        let trimmed = cleaned(text)
        guard !trimmed.isEmpty else { return nil }
        let iso = ISO8601DateFormatter()
        if let date = iso.date(from: trimmed) { return date }
        iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = iso.date(from: trimmed) { return date }
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        for format in rfc822Formats {
            formatter.dateFormat = format
            if let date = formatter.date(from: trimmed) { return date }
        }
        return nil
    }

    /// How old a row says its headline is. One dated ahead of the clock reads
    /// as new, never as "in 2 hours".
    static func age(of date: Date, locale: Locale) -> String {
        min(date, Date()).formatted(.relative(presentation: .named, unitsStyle: .abbreviated).locale(locale))
    }

    // MARK: Resting headline

    /// How long the resting island shows one story before the next.
    static let restingInterval: TimeInterval = 60
    /// A wing wide enough to read a headline in, when the menus leave it.
    static let restingWing: CGFloat = 120
    /// Narrower than this a line holds too few letters to read: the mark and
    /// the points then.
    static let restingHeadlineWing: CGFloat = 96
    /// The wing every resting choice has.
    static let restingCompactWing: CGFloat = 44

    /// A wing of the island resting with a headline, in the `room` the menus
    /// leave beside the camera: the same for every headline, so the island
    /// never changes width as they change.
    static func restingWingWidth(room: CGFloat?) -> CGFloat {
        let available = min(restingWing, max(0, room ?? 0)).rounded(.down)
        return available >= restingHeadlineWing ? available : available >= restingCompactWing ? restingCompactWing : 0
    }

    /// How many stories the resting island goes through.
    static let restingCount = 5

    /// What the island rests with at `now`: the best Hacker News stories by
    /// the front page's own measure, votes against age, best first. Those
    /// without points or a date follow, and equals keep the page's order.
    static func restingStories(_ items: [NotchNewsItem], at now: Date) -> [NotchNewsItem] {
        func rank(_ item: NotchNewsItem) -> Double {
            guard let points = item.points, let date = item.date else { return -1 }
            let hours = max(0, now.timeIntervalSince(date)) / 3600
            return pow(Double(max(1, points) - 1), 0.8) / pow(hours + 2, 1.8)
        }
        let ranked = items.filter { $0.discussion != nil }.enumerated().map { (place: $0.offset, rank: rank($0.element), item: $0.element) }
        return ranked.sorted { $0.rank == $1.rank ? $0.place < $1.place : $0.rank > $1.rank }
            .prefix(restingCount).map(\.item)
    }

    /// Which of `count` stories shows at `date`: one a minute by the clock,
    /// so both wings and every display read the same one.
    static func restingIndex(at date: Date, count: Int) -> Int? {
        guard count > 0 else { return nil }
        let minute = Int((date.timeIntervalSince1970 / restingInterval).rounded(.down))
        return (minute % count + count) % count
    }

    /// How many lines a headline takes in a strip this high: two only where
    /// both show whole.
    static func restingHeadlineLines(stripHeight: CGFloat) -> Int { stripHeight >= 28 ? 2 : 1 }

    /// The mark's side in a wing wide enough for words.
    static func restingMarkSide(stripHeight: CGFloat) -> CGFloat { min(20, stripHeight - 10) }

    /// What stands beside the mark: the story's points and its age under
    /// them, or the points alone in a strip with room for one line.
    static func restingDetails(of story: NotchNewsItem?, stripHeight: CGFloat,
                               language: AppLanguage) -> (points: String?, age: String?) {
        let points = (story?.points).map(FeatureStrings.notchNews(language).points)
        if points != nil, restingHeadlineLines(stripHeight: stripHeight) == 1 { return (points, nil) }
        return (points, story?.date.map { age(of: $0, locale: language.formattingLocale()) })
    }

    // MARK: Merging

    /// Every source's headlines as one list: newest first, undated last,
    /// the same link once (the first source given keeps it), `maxItems` at most.
    static func merge(_ groups: [[NotchNewsItem]]) -> [NotchNewsItem] {
        var seen = Set<String>()
        let unique = groups.joined().filter { seen.insert(linkKey($0.link)).inserted }
        let sorted = unique.enumerated().sorted { a, b in
            switch (a.element.date, b.element.date) {
            case let (x?, y?) where x != y: return x > y
            case (.some, nil): return true
            case (nil, .some): return false
            default: return a.offset < b.offset
            }
        }
        return Array(sorted.prefix(maxItems).map(\.element))
    }

    /// The same page reached with or without a trailing slash, a fragment or
    /// another letter case in its host is one story.
    static func linkKey(_ url: URL) -> String {
        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: true) else { return url.absoluteString }
        components.fragment = nil
        components.scheme = components.scheme?.lowercased()
        components.host = components.host?.lowercased()
        if components.path.hasSuffix("/") { components.path.removeLast() }
        return components.string ?? url.absoluteString
    }
}

/// Reads the handful of elements a headline needs from RSS 2.0 or Atom.
private final class FeedReader: NSObject, XMLParserDelegate {
    struct Entry {
        var title = ""
        var link = ""
        var date = ""
    }

    private(set) var entries: [Entry] = []
    private(set) var feedTitle = ""
    /// The root was `rss` or `feed`.
    private(set) var recognized = false
    private let feed: URL
    private var path: [String] = []
    private var entry: Entry?
    private var text = ""
    /// The title being read is HTML, which spells characters as codes.
    private var isHTML = false
    /// How deep in a title's own markup the reader is. Its words are the
    /// title's, its tags are not.
    private var markup = 0
    /// An Atom entry's alternate link wins over any other it lists.
    private var hasAlternate = false

    init(feed: URL) { self.feed = feed }

    func parser(_ parser: XMLParser, didStartElement name: String, namespaceURI: String?,
                qualifiedName: String?, attributes: [String: String] = [:]) {
        if markup > 0 || path.last == "title" { markup += 1; return }
        let element = name.lowercased()
        if path.isEmpty {
            recognized = element == "rss" || element == "feed"
            if !recognized { parser.abortParsing(); return }
        }
        path.append(element)
        text = ""
        if element == "item" || element == "entry" {
            entry = Entry()
            hasAlternate = false
        } else if element == "title" {
            // RSS has no way to say so, and writes HTML more often than not.
            isHTML = path.first == "rss" || attributes["type"] == "html"
        } else if element == "link", entry != nil, let href = attributes["href"] {
            let relation = attributes["rel"] ?? "alternate"
            if relation == "alternate" {
                entry?.link = href
                hasAlternate = true
            } else if !hasAlternate, entry?.link.isEmpty == true, relation != "self", relation != "enclosure" {
                entry?.link = href
            }
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) { text += string }

    func parser(_ parser: XMLParser, foundCDATA block: Data) {
        text += String(decoding: block, as: UTF8.self)
    }

    func parser(_ parser: XMLParser, didEndElement name: String, namespaceURI: String?, qualifiedName: String?) {
        if markup > 0 { markup -= 1; return }
        let element = name.lowercased()
        defer {
            if path.last == element { path.removeLast() }
            text = ""
        }
        if element == "item" || element == "entry" {
            if let entry { entries.append(entry) }
            entry = nil
            // Enough is read: the rest of a long feed is not needed.
            if entries.count >= NotchNewsSupport.maxItems * 2 { parser.abortParsing() }
            return
        }
        // Only the entry's own children: a title inside its `source` or
        // `author` is someone else's.
        let parent = path.dropLast().last
        guard entry != nil else {
            if element == "title", parent == "channel" || parent == "feed", feedTitle.isEmpty { feedTitle = title }
            return
        }
        guard parent == "item" || parent == "entry" else { return }
        switch element {
        case "title": entry?.title = title
        case "link" where !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !hasAlternate:
            entry?.link = text
        case "pubdate", "dc:date", "published": entry?.date = text
        // Atom's `updated` stands in only when no publication date is given.
        case "updated" where entry?.date.isEmpty == true: entry?.date = text
        default: break
        }
    }

    private var title: String {
        isHTML ? CFXMLCreateStringByUnescapingEntities(nil, text as CFString, nil) as String : text
    }
}
