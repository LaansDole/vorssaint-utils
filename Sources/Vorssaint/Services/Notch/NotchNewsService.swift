// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import Combine

/// What one request came back with: the body, or why there is none.
enum NotchNewsFetchResult {
    case data(Data)
    case failed
}

/// Reads headlines while the News page is among the island's: once when
/// the page opens, every fifteen minutes meanwhile, and on request. Each
/// source is read on its own, so one feed down leaves the others showing.
/// Everything read stays in memory and goes when the feature is turned off.
final class NotchNewsService: ObservableObject {
    static let shared = NotchNewsService()

    typealias Fetcher = (URL, @escaping (NotchNewsFetchResult) -> Void) -> Void

    @Published private(set) var items: [NotchNewsItem] = []
    /// Sources whose last reading failed, as their hosts for the page.
    @Published private(set) var failedHosts: [String] = []
    @Published private(set) var loading = false
    @Published private(set) var lastRefresh: Date?
    /// Whether any source is chosen; without one the page offers Settings.
    @Published private(set) var hasSources = false
    /// With more than one source a row says which it is from; alone, the
    /// name on every row tells nothing.
    @Published private(set) var showsSourceNames = false
    /// Hacker News stories that arrived since the page was last looked at,
    /// for the resting island.
    @Published private(set) var unseenStoryCount = 0
    /// Oldest first, in memory only.
    private(set) var seenStoryIDs: [String] = []

    private(set) var running = false
    private(set) var paused = false
    /// The page is on screen: opening it reads again when the last reading is old.
    var pageVisible = false {
        didSet {
            guard pageVisible else { return }
            markSeen(items)
            if !oldValue { refreshIfDue(interval: NotchNewsSupport.appearInterval) }
        }
    }

    private let fetch: Fetcher
    private let now: () -> Date
    private var timer: Timer?
    private var generation = 0
    private var results: [[NotchNewsItem]?] = []
    private var pending = 0
    private var sources: [NotchNewsSource] = []
    private var sourcesSignature = ""
    /// The Hacker News source whose first reading was taken as seen, so the
    /// stories already there at launch are not counted as new.
    private var seededSource: NotchNewsSource?

    init(fetch: @escaping Fetcher = NotchNewsService.download, now: @escaping () -> Date = Date.init) {
        self.fetch = fetch
        self.now = now
    }

    func syncWithPreferences() {
        guard NotchNewsSupport.isEnabled() else { stop(); return }
        let wanted = NotchNewsSupport.sources()
        let signature = wanted.map(\.url.absoluteString).joined(separator: "\n")
        let changed = signature != sourcesSignature
        sources = wanted
        sourcesSignature = signature
        hasSources = !wanted.isEmpty
        showsSourceNames = wanted.count > 1
        if let seeded = seededSource, !wanted.contains(seeded) { seededSource = nil }
        if !running {
            running = true
            paused = false
            startTimer()
            refresh()
        } else if paused {
            paused = false
            startTimer()
            refreshIfDue(interval: NotchNewsSupport.appearInterval)
        } else if changed {
            // A source added or removed shows at once, not a quarter hour on.
            refresh()
        }
    }

    /// The island is away, as with the display asleep or the Mac locked:
    /// nothing is read until it is back. What was read stays.
    func pause() {
        pageVisible = false
        guard running, !paused else { return }
        paused = true
        timer?.invalidate(); timer = nil
        generation += 1
        loading = false
        pending = 0
    }

    /// Off, or the island itself off: no requests, no timer and no headlines kept.
    func stop() {
        pageVisible = false
        timer?.invalidate(); timer = nil
        generation += 1
        pending = 0
        running = false
        paused = false
        sources = []
        sourcesSignature = ""
        hasSources = false
        showsSourceNames = false
        items = []
        failedHosts = []
        loading = false
        lastRefresh = nil
        seededSource = nil
        seenStoryIDs = []
        unseenStoryCount = 0
    }

    /// The page's refresh button; a tap right after a reading does nothing.
    func refreshNow() {
        refreshIfDue(interval: NotchNewsSupport.manualInterval)
    }

    private func refreshIfDue(interval: TimeInterval) {
        guard running, !paused, !loading else { return }
        if NotchNewsSupport.isDue(last: lastRefresh, now: now(), interval: interval) { refresh() }
    }

    private func startTimer() {
        timer?.invalidate()
        let timer = Timer(timeInterval: NotchNewsSupport.refreshInterval, repeats: true) { [weak self] _ in
            self?.refresh()
        }
        timer.tolerance = 60
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func refresh() {
        guard running, !paused else { return }
        generation += 1
        let generation = generation
        let sources = sources
        lastRefresh = now()
        guard !sources.isEmpty else {
            items = []
            failedHosts = []
            loading = false
            updateUnseen()
            return
        }
        loading = true
        results = Array(repeating: nil, count: sources.count)
        pending = sources.count
        for (index, source) in sources.enumerated() {
            fetch(source.url) { [weak self] result in
                DispatchQueue.main.async {
                    guard let self, self.generation == generation else { return }
                    if case .data(let data) = result, let read = NotchNewsSupport.items(from: data, source: source) {
                        self.results[index] = read
                    }
                    self.pending -= 1
                    if self.pending == 0 { self.finish(sources: sources) }
                }
            }
        }
    }

    private func finish(sources: [NotchNewsSource]) {
        loading = false
        items = NotchNewsSupport.merge(results.compactMap { $0 })
        failedHosts = zip(sources, results).compactMap { $0.1 == nil ? $0.0.host : nil }
        for case let (source, stories?) in zip(sources, results) where seededSource != source {
            guard case .hackerNews = source else { continue }
            seededSource = source
            seenStoryIDs = NotchNewsSupport.seenStories(seenStoryIDs, adding: stories)
        }
        if pageVisible { markSeen(items) } else { updateUnseen() }
    }

    private func markSeen(_ items: [NotchNewsItem]) {
        seenStoryIDs = NotchNewsSupport.seenStories(seenStoryIDs, adding: items)
        updateUnseen()
    }

    private func updateUnseen() {
        let count = NotchNewsSupport.unseenStoryCount(items: items, seen: seenStoryIDs)
        if count != unseenStoryCount { unseenStoryCount = count }
    }

    /// Opens a headline, or its discussion, in the default browser.
    func open(_ url: URL) {
        guard NotchNewsSupport.allowsLink(url) else { return }
        NSWorkspace.shared.open(url)
    }

    // MARK: Network

    /// One ephemeral request over https: no cookies, cache or credentials,
    /// fifteen seconds, two megabytes, and no redirect off https.
    static func download(_ url: URL, completion: @escaping (NotchNewsFetchResult) -> Void) {
        guard NotchNewsSupport.allowsRequest(to: url) else { completion(.failed); return }
        _ = NotchNewsDownload.load(url, completion: completion)
    }
}

private final class NotchNewsDownload: NSObject, URLSessionDataDelegate {
    private var data = Data()
    private var accepted = false
    private let completion: (NotchNewsFetchResult) -> Void
    private init(completion: @escaping (NotchNewsFetchResult) -> Void) { self.completion = completion }

    static func load(_ url: URL, completion: @escaping (NotchNewsFetchResult) -> Void) -> URLSession {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = NotchNewsSupport.requestTimeout
        configuration.timeoutIntervalForResource = NotchNewsSupport.requestTimeout * 2
        configuration.urlCache = nil
        configuration.urlCredentialStorage = nil
        configuration.httpCookieStorage = nil
        configuration.httpShouldSetCookies = false
        configuration.httpAdditionalHeaders = [
            "User-Agent": "\(AppInfo.name)/\(AppInfo.version) (\(AppInfo.repositoryURL.absoluteString))",
            "Accept": "application/rss+xml, application/atom+xml, application/xml, text/xml, application/json;q=0.9, */*;q=0.5",
        ]
        let delegate = NotchNewsDownload(completion: completion)
        let session = URLSession(configuration: configuration, delegate: delegate, delegateQueue: nil)
        session.dataTask(with: url).resume()
        session.finishTasksAndInvalidate()
        return session
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive response: URLResponse,
                    completionHandler: @escaping (URLSession.ResponseDisposition) -> Void) {
        accepted = (response as? HTTPURLResponse)?.statusCode == 200
            && response.expectedContentLength <= NotchNewsSupport.bodyLimit
        completionHandler(accepted ? .allow : .cancel)
    }

    func urlSession(_ session: URLSession, dataTask: URLSessionDataTask, didReceive chunk: Data) {
        guard accepted, chunk.count <= NotchNewsSupport.bodyLimit - data.count else {
            accepted = false
            dataTask.cancel()
            return
        }
        data.append(chunk)
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(NotchNewsSupport.allowsRequest(to: request.url) ? request : nil)
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, didCompleteWithError error: Error?) {
        completion(error == nil && accepted ? .data(data) : .failed)
    }
}
