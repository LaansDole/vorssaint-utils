// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import Combine

/// What one request came back with: the body, or why there is none.
enum NotchNewsFetchResult {
    case data(Data)
    case failed
}

/// Reads headlines while the News page is among the island's: at once, every
/// thirty minutes from then on, and sooner when a source changes, on request
/// after a failure, or when the page opens or the island is back and the last
/// reading is five minutes old. Each source is read on its own, so one feed
/// down leaves the others showing. Everything read stays in memory and goes
/// when the feature is turned off.
final class NotchNewsService: ObservableObject {
    static let shared = NotchNewsService()

    /// Asks for one address and hands back what ends the request early.
    typealias Fetcher = (URL, @escaping (NotchNewsFetchResult) -> Void) -> () -> Void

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
    /// The best Hacker News stories last read, for the resting island: a
    /// reading that fails keeps them. In memory only.
    @Published private(set) var restingStories: [NotchNewsItem] = []

    private(set) var running = false
    private(set) var paused = false
    /// The page is on screen: opening it reads again when the last reading is old.
    var pageVisible = false {
        didSet {
            if pageVisible, !oldValue { refreshIfDue(interval: NotchNewsSupport.appearInterval) }
        }
    }

    private let fetch: Fetcher
    private let now: () -> Date
    private let settling: TimeInterval
    private var timer: Timer?
    private var generation = 0
    private var results: [[NotchNewsItem]?] = []
    /// What each source last gave: a reading that fails keeps it.
    private var read: [NotchNewsSource: [NotchNewsItem]] = [:]
    private var pending = 0
    /// Ends each request of the reading under way.
    private var cancels: [() -> Void] = []
    /// The reading waiting for the sources to stop changing.
    private var settleWork: DispatchWorkItem?
    private var sources: [NotchNewsSource] = []
    private var sourcesSignature = ""

    init(fetch: @escaping Fetcher = NotchNewsService.download, now: @escaping () -> Date = Date.init,
         settling: TimeInterval = NotchNewsSupport.settleInterval) {
        self.fetch = fetch
        self.now = now
        self.settling = settling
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
        // Hacker News switched off takes its stories from the resting island at once.
        if !restingStories.isEmpty, !wanted.contains(where: \.isHackerNews) { restingStories = [] }
        if !running {
            running = true
            paused = false
            startTimer()
            refresh()
        } else if paused {
            paused = false
            startTimer()
            if changed { refresh() } else { refreshIfDue(interval: NotchNewsSupport.appearInterval) }
        } else if changed {
            // A source added or removed shows soon, not half an hour on.
            refreshOnceSettled()
        }
    }

    /// The island is away, as with the display asleep or the Mac locked:
    /// nothing is read until it is back. What was read stays.
    func pause() {
        pageVisible = false
        guard running, !paused else { return }
        paused = true
        timer?.invalidate(); timer = nil
        // A reading cut short gave nothing, so another is due as soon as the
        // island is back.
        if loading { lastRefresh = nil }
        dropReading()
    }

    /// Off, or the island itself off: no requests, no timer and no headlines kept.
    func stop() {
        pageVisible = false
        timer?.invalidate(); timer = nil
        dropReading()
        running = false
        paused = false
        sources = []
        sourcesSignature = ""
        hasSources = false
        showsSourceNames = false
        read = [:]
        items = []
        failedHosts = []
        lastRefresh = nil
        restingStories = []
    }

    /// The page's button after a reading failed: tries again at once, unless
    /// a reading is under way.
    func refreshNow() {
        if !loading { refresh() }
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

    /// Reads the sources once they stop changing: an address half typed is
    /// somebody else's, and every key would read all the others again.
    private func refreshOnceSettled() {
        guard !sources.isEmpty else { refresh(); return }
        dropReading()
        loading = true
        let work = DispatchWorkItem { [weak self] in self?.refresh() }
        settleWork = work
        DispatchQueue.main.asyncAfter(deadline: .now() + settling, execute: work)
    }

    /// Ends the reading under way, or about to start: its requests stop, and
    /// an answer already on its way no longer counts.
    private func dropReading() {
        settleWork?.cancel(); settleWork = nil
        generation += 1
        cancels.forEach { $0() }
        cancels = []
        pending = 0
        loading = false
    }

    private func refresh() {
        guard running, !paused else { return }
        dropReading()
        let generation = generation
        let sources = sources
        lastRefresh = now()
        guard !sources.isEmpty else {
            read = [:]
            items = []
            failedHosts = []
            return
        }
        loading = true
        results = Array(repeating: nil, count: sources.count)
        pending = sources.count
        cancels = sources.enumerated().map { index, source in
            fetch(source.url) { [weak self] result in
                // Parsed where the answer arrives, off the main thread: a
                // feed can be two megabytes.
                let items: [NotchNewsItem]?
                if case .data(let data) = result { items = NotchNewsSupport.items(from: data, source: source) } else { items = nil }
                DispatchQueue.main.async {
                    guard let self, self.generation == generation else { return }
                    self.results[index] = items
                    self.pending -= 1
                    if self.pending == 0 { self.finish(sources: sources) }
                }
            }
        }
    }

    private func finish(sources: [NotchNewsSource]) {
        loading = false
        cancels = []
        for (source, result) in zip(sources, results) where result != nil { read[source] = result }
        read = read.filter { sources.contains($0.key) }
        items = NotchNewsSupport.merge(sources.compactMap { read[$0] })
        // Two feeds of one site are one name on the page.
        var named = Set<String>()
        failedHosts = zip(sources, results).compactMap { $0.1 == nil && named.insert($0.0.host).inserted ? $0.0.host : nil }
        // Only a reading Hacker News answered replaces what the island rests
        // with. Its own stories: busy feeds can fill the page's thirty rows,
        // and the island must not lose its headline to them.
        guard let read = zip(sources, results).first(where: { $0.0.isHackerNews })?.1 else { return }
        let stories = NotchNewsSupport.restingStories(NotchNewsSupport.merge([read]), at: now())
        if stories != restingStories { restingStories = stories }
    }

    /// Opens a headline, or its discussion, in the default browser.
    func open(_ url: URL) {
        guard NotchNewsSupport.allowsLink(url) else { return }
        NSWorkspace.shared.open(url)
    }

    // MARK: Network

    /// One ephemeral request over https: no cookies, cache or credentials,
    /// fifteen seconds, two megabytes, and no redirect off https.
    static func download(_ url: URL, completion: @escaping (NotchNewsFetchResult) -> Void) -> () -> Void {
        guard NotchNewsSupport.allowsRequest(to: url) else { completion(.failed); return {} }
        let task = NotchNewsDownload.load(url, completion: completion)
        return { task.cancel() }
    }
}

final class NotchNewsDownload: NSObject, URLSessionDataDelegate {
    private var data = Data()
    private var accepted = false
    private let completion: (NotchNewsFetchResult) -> Void
    private init(completion: @escaping (NotchNewsFetchResult) -> Void) { self.completion = completion }

    static var configuration: URLSessionConfiguration {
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
            // Left out, the system sends the Mac's own list of languages.
            "Accept-Language": "*",
        ]
        return configuration
    }

    static func load(_ url: URL, completion: @escaping (NotchNewsFetchResult) -> Void) -> URLSessionTask {
        let delegate = NotchNewsDownload(completion: completion)
        let session = URLSession(configuration: configuration, delegate: delegate, delegateQueue: nil)
        let task = session.dataTask(with: url)
        task.resume()
        session.finishTasksAndInvalidate()
        return task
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
