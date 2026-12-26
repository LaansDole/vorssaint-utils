// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

enum NotchNewsTests {
    static func run(_ suite: TestSuite) {
        feedListContracts(suite)
        rssContracts(suite)
        titleContracts(suite)
        atomContracts(suite)
        escapedTitleContracts(suite)
        dateContracts(suite)
        hackerNewsContracts(suite)
        mergeContracts(suite)
        featureContracts(suite)
        linkContracts(suite)
        serviceContracts(suite)
        restingHeadlineContracts(suite)
        restingContracts(suite)
        tileContracts(suite)
        sourceNameContracts(suite)
    }

    /// A row names its source only when there is more than one to tell apart.
    static func sourceNameContracts(_ suite: TestSuite) {
        let defaults = UserDefaults.standard
        let saved = [DefaultsKey.notchEnabled, DefaultsKey.notchNewsHackerNews, DefaultsKey.notchNewsFeeds,
                     DefaultsKey.notchHiddenModules, AppFeature.notchNews.availabilityKey, AppFeature.notch.availabilityKey]
            .map { ($0, defaults.object(forKey: $0)) }
        defer { for (key, value) in saved { defaults.set(value, forKey: key) } }
        defaults.set(true, forKey: AppFeature.notch.availabilityKey)
        defaults.set(true, forKey: AppFeature.notchNews.availabilityKey)
        defaults.set(true, forKey: DefaultsKey.notchEnabled)
        defaults.set("", forKey: DefaultsKey.notchHiddenModules)
        let h = Harness()
        func names(hackerNews: Bool, feeds: String) -> Bool {
            defaults.set(hackerNews, forKey: DefaultsKey.notchNewsHackerNews)
            defaults.set(feeds, forKey: DefaultsKey.notchNewsFeeds)
            h.service.syncWithPreferences()
            return h.service.showsSourceNames
        }
        suite.expect(!h.service.showsSourceNames && !names(hackerNews: true, feeds: ""),
                     "with Hacker News alone no row repeats its name")
        suite.expect(names(hackerNews: true, feeds: "https://a.example/feed"), "with a feed beside it every row says where it is from")
        suite.expect(!names(hackerNews: false, feeds: "https://a.example/feed")
                        && names(hackerNews: false, feeds: "https://a.example/feed\nhttps://c.example/rss"),
                     "one feed alone is not named either, two are")
        suite.expect(!names(hackerNews: false, feeds: ""), "and no source names nothing")
        _ = names(hackerNews: true, feeds: "https://a.example/feed")
        h.service.stop()
        suite.expect(!h.service.showsSourceNames, "turned off, nothing is named")
    }

    /// The At rest tiles in Settings: one row while each keeps 116 points,
    /// otherwise two balanced rows.
    static func tileContracts(_ suite: TestSuite) {
        func columns(_ width: CGFloat) -> [Int] { (1...5).map { NotchLayout.restingTileColumns(count: $0, width: width) } }
        suite.expect(columns(486) == [1, 2, 3, 2, 3], "in the narrowest window five tiles are three and two, four are two and two")
        suite.expect(columns(914) == [1, 2, 3, 4, 5], "a wide window keeps every tile in one row")
        suite.expect(columns(0) == [1, 2, 3, 2, 3], "three tiles or fewer never wrap")
        suite.expect(NotchLayout.restingTileColumns(count: 5, width: 620) == 5 && NotchLayout.restingTileColumns(count: 5, width: 619) == 3
                        && NotchLayout.restingTileColumns(count: 4, width: 494) == 4 && NotchLayout.restingTileColumns(count: 4, width: 493) == 2,
                     "the row wraps exactly where a tile would get under 116 points")
        suite.expect(NotchLayout.restingTileColumns(count: 0, width: 500) == 1, "no tiles still make one column")
    }

    static let feed = URL(string: "https://example.com/blog/feed.xml")!

    static let rss = """
    <?xml version="1.0" encoding="UTF-8"?>
    <rss version="2.0" xmlns:atom="http://www.w3.org/2005/Atom" xmlns:dc="http://purl.org/dc/elements/1.1/">
      <channel>
        <title>Example  Blog</title>
        <link>https://example.com/</link>
        <atom:link href="https://example.com/blog/feed.xml" rel="self" type="application/rss+xml"/>
        <image><title>Logo</title><link>https://example.com/logo</link></image>
        <item>
          <title><![CDATA[Ships & <b>harbours</b>]]></title>
          <link>https://example.com/ships</link>
          <pubDate>Tue, 22 Dec 2026 10:30:00 +0000</pubDate>
        </item>
        <item>
          <title>Tea &amp; biscuits
             at four</title>
          <link>
            /tea
          </link>
          <dc:date>2026-12-21T08:00:00Z</dc:date>
        </item>
        <item><title>No link at all</title></item>
        <item><title>A file</title><link>file:///etc/passwd</link></item>
        <item><title>A script</title><link>javascript:alert(1)</link></item>
        <item><title>   </title><link>https://example.com/untitled</link></item>
        <item><title>Undated</title><link>http://example.com/undated</link><pubDate>someday</pubDate></item>
      </channel>
    </rss>
    """

    static let atom = """
    <?xml version="1.0" encoding="utf-8"?>
    <feed xmlns="http://www.w3.org/2005/Atom">
      <title type="text">Atom Example</title>
      <link href="https://atom.example/"/>
      <updated>2026-12-22T12:00:00Z</updated>
      <entry>
        <title>First entry</title>
        <link rel="self" href="https://atom.example/api/1"/>
        <link rel="enclosure" href="https://atom.example/1.mp3"/>
        <link rel="alternate" type="text/html" href="https://atom.example/first"/>
        <link rel="related" href="https://atom.example/related"/>
        <updated>2026-12-22T11:00:00Z</updated>
        <published>2026-12-20T09:15:30.250+01:00</published>
        <source><title>Somewhere else</title></source>
        <author><name>Ann</name></author>
      </entry>
      <entry>
        <title type="html"><![CDATA[Second entry]]></title>
        <link href="second"/>
        <updated>2026-12-19T00:00:00Z</updated>
      </entry>
    </feed>
    """

    private static func time(_ text: String) -> Date { ISO8601DateFormatter().date(from: text)! }

    private static func feedListContracts(_ suite: TestSuite) {
        let list = NotchNewsSupport.feeds(from: """
          https://example.com/feed.xml
        http://example.com/plain.xml

        HTTPS://Example.com/feed.xml
        not a feed
        https://
        ftp://example.com/feed
        https://user:secret@example.com/private.xml
        https://other.example/rss?x=1
        """)
        suite.expect(list.urls.map(\.absoluteString) == ["https://example.com/feed.xml", "https://other.example/rss?x=1"],
                     "only https addresses are read, blank lines are skipped and the same feed counts once")
        suite.expect(list.rejected == ["http://example.com/plain.xml", "not a feed", "https://", "ftp://example.com/feed",
                                       "https://user:secret@example.com/private.xml"],
                     "plain http, other schemes, malformed lines and addresses carrying a password are named back")
        let many = (1...13).map { "https://feed\($0).example/rss" }.joined(separator: "\n")
        let capped = NotchNewsSupport.feeds(from: many)
        suite.expect(capped.urls.count == NotchNewsSupport.maxFeeds && capped.overLimit == 3 && capped.rejected.isEmpty
                        && capped.urls.first?.host == "feed1.example",
                     "ten feeds are read, in the order typed, and the rest are counted")
        suite.expect(NotchNewsSupport.feeds(from: " \n\n") == NotchNewsFeedList(), "an empty box has no feeds and no complaints")
        suite.expect(FeatureStrings.notchNews(.enUS).overLimit == "Only the first 10 feeds are read."
                        && AppLanguage.allCases.allSatisfy { FeatureStrings.notchNews($0).overLimit.contains("10") },
                     "too many feeds are told how many are read, not how many are left out")
        suite.expect(NotchNewsSupport.feeds(from: "not a feed\nnot a feed\n  not a feed").rejected == ["not a feed"],
                     "the same bad line typed again is named once, as each message is told apart by its line")
        suite.expect(NotchNewsSupport.allowsRequest(to: URL(string: "https://example.com/a"))
                        && !NotchNewsSupport.allowsRequest(to: URL(string: "http://example.com/a"))
                        && !NotchNewsSupport.allowsRequest(to: URL(string: "file:///tmp/a"))
                        && !NotchNewsSupport.allowsRequest(to: nil),
                     "a request or a redirect goes ahead only over https")
        suite.expect(NotchNewsDownload.configuration.httpAdditionalHeaders?["Accept-Language"] as? String == "*",
                     "a request does not tell a feed's server which languages the Mac is set to")
    }

    private static func rssContracts(_ suite: TestSuite) {
        let items = NotchNewsSupport.feedItems(from: Data(rss.utf8), feed: feed) ?? []
        suite.expect(items.map(\.title) == ["Ships & <b>harbours</b>", "Tea & biscuits at four", "Undated"],
                     "RSS items keep CDATA titles as written and entity titles on one line; items without a title or a web link are left out")
        suite.expect(items.map(\.link.absoluteString) == ["https://example.com/ships", "https://example.com/tea",
                                                           "http://example.com/undated"],
                     "a relative link is read against the feed's address, and the channel's own links are not items")
        suite.expect(items.allSatisfy { $0.source == "Example Blog" && $0.points == nil && $0.discussion == nil },
                     "the channel's title names the source, not its image's")
        suite.expect(items.map(\.date) == [time("2026-12-22T10:30:00Z"), time("2026-12-21T08:00:00Z"), nil],
                     "pubDate and dc:date are read, and a date that is not one is no date")
        let untitled = "<rss><channel><item><title>One</title><link>https://example.com/1</link></item></channel></rss>"
        suite.expect(NotchNewsSupport.feedItems(from: Data(untitled.utf8), feed: feed)?.first?.source == "example.com",
                     "a feed without a title is named by its host")
        let cut = "<rss><channel><title>Cut</title><item><title>Whole</title><link>https://example.com/w</link></item><item><title>Half"
        suite.expect(NotchNewsSupport.feedItems(from: Data(cut.utf8), feed: feed)?.map(\.title) == ["Whole"],
                     "a feed cut off partway still gives the items before the cut")
        suite.expect(NotchNewsSupport.feedItems(from: Data("<html><body><item><title>x</title></item></body></html>".utf8), feed: feed) == nil
                        && NotchNewsSupport.feedItems(from: Data("not xml".utf8), feed: feed) == nil
                        && NotchNewsSupport.feedItems(from: Data(), feed: feed) == nil,
                     "a web page, plain text or nothing at all is a failure, not an empty feed")
        suite.expect(NotchNewsSupport.feedItems(from: Data("<rss><channel><title>Quiet</title></channel></rss>".utf8), feed: feed) == [],
                     "a feed with no items is empty, not failed")
        let long = "<rss><channel>" + (1...200).map { "<item><title>T\($0)</title><link>https://example.com/\($0)</link></item>" }.joined()
            + "</channel></rss>"
        suite.expect(NotchNewsSupport.feedItems(from: Data(long.utf8), feed: feed)?.count == NotchNewsSupport.maxItems,
                     "a long feed gives only as many items as the page can show")
    }

    /// A title is somebody else's text: it stays one plain line whatever it carries.
    private static func titleContracts(_ suite: TestSuite) {
        func hits(_ title: String) -> [String]? {
            let object: [String: Any] = ["hits": [["objectID": "1", "title": title]]]
            return (try? JSONSerialization.data(withJSONObject: object)).flatMap(NotchNewsSupport.hackerNewsItems)?.map(\.title)
        }
        suite.expect(hits("Read \u{202E}gpj.exe\u{202C}\u{7} \u{2067}now\u{2069}\u{0}\u{9B}") == ["Read gpj.exe now"],
                     "marks that turn the text after them around, and control characters, are left out of a title")
        suite.expect(hits("\u{202E}\u{7}") == [], "a title of nothing else is no title")
        let joined = "👨‍👩‍👧 نمی‌خواهم \u{200F}(עברית)\u{200F} 🏴󠁧󠁢󠁥󠁮󠁧󠁿"
        suite.expect(hits(joined) == [joined], "joined emoji, Persian and marked Hebrew read as written")
        let long = hits(String(repeating: "word ", count: 50_000))?.first ?? ""
        suite.expect(long.unicodeScalars.count == NotchNewsSupport.maxTitle && long.hasPrefix("word word"),
                     "a title longer than any row is cut before it is measured or drawn")
        let stacked = hits("a" + String(repeating: "\u{301}", count: 50_000))?.first ?? ""
        suite.expect(stacked.unicodeScalars.count == NotchNewsSupport.maxTitle, "one letter under endless accents is cut too")
        let feedName = "<rss><channel><title>Bl\u{202E}og</title><item><title>T</title><link>https://example.com/1</link></item></channel></rss>"
        suite.expect(NotchNewsSupport.feedItems(from: Data(feedName.utf8), feed: feed)?.first?.source == "Blog",
                     "a feed's own name is held to the same")
    }

    private static func atomContracts(_ suite: TestSuite) {
        let items = NotchNewsSupport.feedItems(from: Data(atom.utf8), feed: URL(string: "https://atom.example/feeds/all.atom")!) ?? []
        suite.expect(items.map(\.title) == ["First entry", "Second entry"]
                        && items.allSatisfy { $0.source == "Atom Example" },
                     "Atom entries keep their own titles, not their source's, under the feed's title")
        suite.expect(items.map(\.link.absoluteString) == ["https://atom.example/first", "https://atom.example/feeds/second"],
                     "the alternate link is the entry's page wherever it is listed, and a link without rel is one")
        suite.expect(items.map(\.date) == [time("2026-12-20T08:15:30Z").addingTimeInterval(0.25), time("2026-12-19T00:00:00Z")],
                     "published wins over updated, with fractions of a second and an offset; updated stands in alone")
    }

    /// Feeds hand over titles as HTML more often than as plain text, WordPress
    /// among them; Atom says which it is.
    private static func escapedTitleContracts(_ suite: TestSuite) {
        func atomTitle(_ title: String) -> String? {
            let xml = "<feed xmlns=\"http://www.w3.org/2005/Atom\"><title type=\"html\">Tom &amp;amp; Co</title><entry>\(title)"
                + "<link href=\"https://w.example/1\"/></entry></feed>"
            return NotchNewsSupport.feedItems(from: Data(xml.utf8), feed: feed)?.first.map { "\($0.source): \($0.title)" }
        }
        suite.expect(atomTitle("<title type=\"html\"><![CDATA[WordPress 6.7 &#8220;Rollins&#8221; &amp; more]]></title>")
                        == "Tom & Co: WordPress 6.7 “Rollins” & more",
                     "an Atom title written as HTML reads as text, not as its character codes")
        suite.expect(atomTitle("<title type=\"html\">AT&amp;amp;T: it&amp;#8217;s fine</title>") == "Tom & Co: AT&T: it’s fine",
                     "escaped or in CDATA alike")
        suite.expect(atomTitle("<title>Why &amp;amp; is not &amp;</title>") == "Tom & Co: Why &amp; is not &"
                        && atomTitle("<title type=\"text\">Use &amp;lt;b&amp;gt;</title>") == "Tom & Co: Use &lt;b&gt;",
                     "one that is plain text keeps every character")
        let rss = "<rss><channel><title>B</title><item><title><![CDATA[Fish &amp; chips &#8211; R&D; &#x202E;now &#0;]]></title>"
            + "<link>https://example.com/1</link></item></channel></rss>"
        suite.expect(NotchNewsSupport.feedItems(from: Data(rss.utf8), feed: feed)?.first?.title == "Fish & chips – R&D; now",
                     "RSS, which cannot say, reads the codes as well, and a hidden character spelled out as one is still left out")
        let journal = "<rss><channel><title>The <b>Cell</b></title><item><title>Growth of <i>E. <b>coli</b></i> in space</title>"
            + "<link>https://example.com/1</link></item></channel></rss>"
        let marked = NotchNewsSupport.feedItems(from: Data(journal.utf8), feed: feed)?.first
        suite.expect(marked?.title == "Growth of E. coli in space" && marked?.source == "The Cell"
                        && marked?.link == URL(string: "https://example.com/1"),
                     "markup inside a title keeps all of its words and none of its tags")
        suite.expect(atomTitle("<title type=\"xhtml\"><div xmlns=\"http://www.w3.org/1999/xhtml\">Less <em>is</em> more</div></title>")
                        == "Tom & Co: Less is more",
                     "an Atom title written as XHTML is a headline too")
    }

    private static func dateContracts(_ suite: TestSuite) {
        let cases: [(String, String?)] = [
            ("Tue, 22 Dec 2026 10:30:00 +0000", "2026-12-22T10:30:00Z"),
            ("Tue, 22 Dec 2026 10:30:00 GMT", "2026-12-22T10:30:00Z"),
            ("Tue, 22 Dec 2026 05:30:00 EST", "2026-12-22T10:30:00Z"),
            ("22 Dec 2026 12:30:00 +0200", "2026-12-22T10:30:00Z"),
            ("Tue, 22 Dec 2026 10:30 +0000", "2026-12-22T10:30:00Z"),
            ("  2026-12-22T10:30:00Z ", "2026-12-22T10:30:00Z"),
            ("2026-12-22T11:30:00+01:00", "2026-12-22T10:30:00Z"),
            ("yesterday", nil), ("", nil),
        ]
        for (text, expected) in cases {
            suite.expect(NotchNewsSupport.date(from: text) == expected.map(time), "date \"\(text)\" reads as \(expected ?? "none")")
        }
        func age(_ seconds: TimeInterval) -> String {
            NotchNewsSupport.age(of: Date(timeIntervalSinceNow: seconds), locale: Locale(identifier: "en_US"))
        }
        suite.expect(age(7200) == "now" && age(-7200).hasSuffix("ago"),
                     "a headline dated ahead of the clock is new, never in the future")
    }

    private static func hackerNewsContracts(_ suite: TestSuite) {
        suite.expect(NotchNewsSupport.hackerNewsURL(minPoints: 250).absoluteString
                        == "https://hn.algolia.com/api/v1/search?tags=front_page&numericFilters=points%3E%3D250&hitsPerPage=30"
                        && NotchNewsSupport.hackerNewsURL(minPoints: 3).absoluteString.contains("points%3E%3D10&")
                        && NotchNewsSupport.hackerNewsURL(minPoints: 99_999).absoluteString.contains("points%3E%3D1000&"),
                     "the front page is asked for stories with the chosen points, kept within 10 and 1000")
        let json = """
        {"hits":[
          {"objectID":"101","title":"A linked story","url":"https://example.org/story","points":321,"num_comments":45,"created_at_i":1798000000},
          {"objectID":"102","title":"Ask HN: no link?","url":null,"points":150,"num_comments":12,"created_at_i":1798000600},
          {"objectID":"103","title":"Odd link","url":"javascript:alert(1)","points":120,"num_comments":0,"created_at_i":1798000700},
          {"objectID":"104","title":null,"url":"https://example.org/untitled","points":1},
          {"objectID":"1&x=<y>","title":"Bad id","url":"https://example.org/bad"},
          {"objectID":"105","title":"Bare","_tags":["story"]}
        ],"nbHits":6}
        """
        let items = NotchNewsSupport.hackerNewsItems(from: Data(json.utf8)) ?? []
        suite.expect(items.map(\.title) == ["A linked story", "Ask HN: no link?", "Odd link", "Bare"],
                     "stories without a title or with an id that is not a number are left out")
        suite.expect(items.map(\.link.absoluteString) == ["https://example.org/story", "https://news.ycombinator.com/item?id=102",
                                                           "https://news.ycombinator.com/item?id=103",
                                                           "https://news.ycombinator.com/item?id=105"],
                     "a story without a link, or with one that is not a web page, opens its discussion")
        suite.expect(items.map(\.discussion?.absoluteString) == (["101", "102", "103", "105"] as [String]).map {
                            "https://news.ycombinator.com/item?id=\($0)" as String? }
                        && items[0].points == 321 && items[0].comments == 45 && items[3].points == nil
                        && items[0].date == Date(timeIntervalSince1970: 1_798_000_000) && items[3].date == nil
                        && items.allSatisfy { $0.source == "Hacker News" },
                     "every story carries its discussion, and its points, comments and time when given")
        suite.expect(NotchNewsSupport.hackerNewsItems(from: Data("{\"hits\":[]}".utf8)) == []
                        && NotchNewsSupport.hackerNewsItems(from: Data("<html>".utf8)) == nil
                        && NotchNewsSupport.hackerNewsItems(from: Data("{\"message\":\"rate limited\"}".utf8)) == nil,
                     "no stories is an empty list; an answer that is not the search's is a failure")
    }

    private static func mergeContracts(_ suite: TestSuite) {
        func item(_ title: String, _ link: String, _ source: String, _ date: Date?, points: Int? = nil) -> NotchNewsItem {
            NotchNewsItem(title: title, link: URL(string: link)!, source: source, date: date, points: points)
        }
        let base = time("2026-12-22T10:00:00Z")
        let hn = [item("HN old", "https://a.example/old", "Hacker News", base.addingTimeInterval(-3600), points: 200),
                  item("HN shared", "https://a.example/shared", "Hacker News", base.addingTimeInterval(-600), points: 300)]
        let blog = [item("Blog new", "https://b.example/new", "Blog", base),
                    item("Blog shared", "https://A.example/shared/#top", "Blog", base.addingTimeInterval(-10)),
                    item("Blog undated 1", "https://b.example/u1", "Blog", nil),
                    item("Blog undated 2", "https://b.example/u2", "Blog", nil)]
        let merged = NotchNewsSupport.merge([hn, blog])
        suite.expect(merged.map(\.title) == ["Blog new", "HN shared", "HN old", "Blog undated 1", "Blog undated 2"],
                     "sources merge newest first, undated last in their own order, and a shared link shows once")
        suite.expect(merged[1].points == 300, "the first source given keeps a shared story, so Hacker News keeps its points")
        let many = (0..<50).map { item("T\($0)", "https://c.example/\($0)", "C", base.addingTimeInterval(Double($0))) }
        let capped = NotchNewsSupport.merge([many, hn])
        suite.expect(capped.count == NotchNewsSupport.maxItems && capped.first?.title == "T49" && capped.last?.title == "T20",
                     "only the thirty newest are kept")
        suite.expect(NotchNewsSupport.merge([]).isEmpty && NotchNewsSupport.merge([[], []]).isEmpty, "nothing merges to nothing")
        let now = base
        suite.expect(NotchNewsSupport.isDue(last: nil, now: now, interval: 60)
                        && !NotchNewsSupport.isDue(last: now.addingTimeInterval(-59), now: now, interval: 60)
                        && NotchNewsSupport.isDue(last: now.addingTimeInterval(-60), now: now, interval: 60)
                        && NotchNewsSupport.isDue(last: now.addingTimeInterval(30), now: now, interval: 60),
                     "a reading is due when none was made, when the last is old enough, or when the clock went back")
        suite.expect(NotchNewsSupport.refreshInterval == 1800 && NotchNewsSupport.appearInterval == 300,
                     "the sources are read every thirty minutes, and on opening the page only after five")
    }
}

extension NotchNewsTests {
    /// The feature itself: opt-in, a plain https reader with no permission,
    /// and three preferences that travel with a settings backup.
    static func featureContracts(_ suite: TestSuite) {
        suite.expect(!AppFeature.notchNews.installedByDefault
                        && AppFeature.availabilityDefaults[AppFeature.notchNews.availabilityKey] as? Bool == false
                        && !AppFeature.notch.initialInstallGroup.contains(.notchNews)
                        && AppFeature.dynamicIslandExtensions.contains(.notchNews),
                     "News waits on the Features page: an update or a fresh island never installs it")
        suite.expect(AppFeature.notchNews.permissions.isEmpty && AppFeature.notchNews.enabledKeys.isEmpty
                        && !AppFeature.notchNews.monitorsPermissionChanges
                        && AppFeature.notchNews.group == .dynamicIsland
                        && FeatureVisibilitySupport.features(for: .notch).contains(.notchNews),
                     "it asks no permission and lives with the island's other extensions")
        let keys = [DefaultsKey.notchNewsHackerNews, DefaultsKey.notchNewsHackerNewsMinPoints, DefaultsKey.notchNewsFeeds]
        suite.expect(Defaults.registeredDefaults[DefaultsKey.notchNewsHackerNews] as? Bool == true
                        && Defaults.registeredDefaults[DefaultsKey.notchNewsHackerNewsMinPoints] as? Int == 100
                        && Defaults.registeredDefaults[DefaultsKey.notchNewsFeeds] as? String == ""
                        && SettingsBackupSupport.exportKeys().isSuperset(of: keys),
                     "Hacker News at 100 points and no feeds to begin with, all three carried by a backup")
        for language in AppLanguage.allCases {
            let text = FeatureStrings.notchNews(language)
            let values = Mirror(reflecting: text).children.compactMap { $0.value as? String }
            suite.expect(!values.contains { $0.isEmpty || $0.contains("\u{2014}") || $0.contains("...") },
                         "every News string is written, without em dashes or three periods (\(language.rawValue))")
            suite.expect(text.restingTitle == "Hacker News",
                         "Hacker News keeps its own name (\(language.rawValue))")
            suite.expect([text.rejectedFormat, text.loadFailedFormat].allSatisfy { $0.contains("%@") }
                            && [text.overLimitFormat, text.pointsOne, text.pointsFew, text.pointsMany,
                                text.commentsOne, text.commentsFew, text.commentsMany].allSatisfy { $0.contains("%d") },
                         "formats take their value (\(language.rawValue))")
        }
        let en = FeatureStrings.notchNews(.enUS)
        suite.expect(en.points(1) == "1 point" && en.points(2) == "2 points" && en.comments(0) == "0 comments"
                        && en.loadFailed("example.com") == "Couldn’t load example.com",
                     "English counts agree with their number")
        let ru = FeatureStrings.notchNews(.ru)
        suite.expect(ru.points(1) == "1 очко" && ru.points(3) == "3 очка" && ru.points(5) == "5 очков"
                        && ru.points(11) == "11 очков" && ru.points(21) == "21 очко" && ru.comments(22) == "22 комментария",
                     "Russian agrees by the last digits")
        let sk = FeatureStrings.notchNews(.sk)
        suite.expect(sk.points(1) == "1 bod" && sk.points(2) == "2 body" && sk.points(5) == "5 bodov" && sk.points(21) == "21 bodov",
                     "Slovak agrees by the whole number")
    }
}

extension NotchNewsTests {
    /// A service with a fetcher that answers only when the test says so, and
    /// a clock the test moves.
    private final class Harness {
        var now = Date(timeIntervalSince1970: 1_798_000_000)
        var requests: [URL] = []
        /// Requests ended before they were answered.
        var cancelled: [URL] = []
        var answers: [URL: NotchNewsFetchResult] = [:]
        private var waiting: [(URL, (NotchNewsFetchResult) -> Void)] = []
        lazy var service = NotchNewsService(fetch: { [unowned self] url, completion in
            self.requests.append(url)
            self.waiting.append((url, completion))
            return { self.cancelled.append(url) }
        }, now: { [unowned self] in self.now }, settling: 0)

        /// Answers every request made so far, a change of sources that has
        /// just settled included, and lets the main queue deliver.
        func answer() {
            settle()
            let pending = waiting
            waiting = []
            for (url, completion) in pending { completion(answers[url] ?? .failed) }
            settle()
        }

        func settle() {
            RunLoop.main.run(until: Date().addingTimeInterval(0.01))
        }
    }

    static func serviceContracts(_ suite: TestSuite) {
        let defaults = UserDefaults.standard
        let saved = [DefaultsKey.notchEnabled, DefaultsKey.notchNewsHackerNews, DefaultsKey.notchNewsHackerNewsMinPoints,
                     DefaultsKey.notchNewsFeeds, DefaultsKey.notchHiddenModules, AppFeature.notchNews.availabilityKey,
                     AppFeature.notch.availabilityKey]
            .map { ($0, defaults.object(forKey: $0)) }
        defer { for (key, value) in saved { defaults.set(value, forKey: key) } }
        defaults.set(true, forKey: AppFeature.notch.availabilityKey)
        defaults.set(true, forKey: DefaultsKey.notchEnabled)
        defaults.set(true, forKey: DefaultsKey.notchNewsHackerNews)
        defaults.set(150, forKey: DefaultsKey.notchNewsHackerNewsMinPoints)
        defaults.set("https://a.example/feed\nhttp://b.example/feed\nhttps://c.example/rss", forKey: DefaultsKey.notchNewsFeeds)
        defaults.set("", forKey: DefaultsKey.notchHiddenModules)
        let hn = NotchNewsSupport.hackerNewsURL(minPoints: 150)
        let a = URL(string: "https://a.example/feed")!, c = URL(string: "https://c.example/rss")!

        defaults.set(false, forKey: AppFeature.notchNews.availabilityKey)
        suite.expect(!NotchNewsSupport.isEnabled() && NotchNewsSupport.sources().isEmpty,
                     "uninstalled, News has no sources to read")
        let off = Harness()
        off.service.syncWithPreferences()
        off.service.pageVisible = true
        off.service.refreshNow()
        suite.expect(off.requests.isEmpty && !off.service.running && !off.service.hasSources,
                     "an uninstalled feature makes no request, however the page is asked")

        defaults.set(true, forKey: AppFeature.notchNews.availabilityKey)
        suite.expect(NotchNewsSupport.isEnabled()
                        && NotchNewsSupport.sources() == [.hackerNews(minPoints: 150), .feed(a), .feed(c)],
                     "installed, Hacker News at its points comes first, then the https feeds in order")
        defaults.set("news", forKey: DefaultsKey.notchHiddenModules)
        suite.expect(!NotchNewsSupport.isEnabled(), "a hidden News page stops the reading too")
        defaults.set("", forKey: DefaultsKey.notchHiddenModules)

        let h = Harness()
        h.answers[hn] = .data(Data("""
        {"hits":[{"objectID":"1","title":"Story","url":"https://s.example/1","points":200,"num_comments":3,"created_at_i":1797900000}]}
        """.utf8))
        h.answers[a] = .data(Data("<rss><channel><title>A</title><item><title>From A</title><link>https://a.example/1</link><pubDate>Tue, 22 Dec 2026 10:00:00 +0000</pubDate></item></channel></rss>".utf8))
        h.service.syncWithPreferences()
        suite.expect(h.requests == [hn, a, c] && h.service.loading && h.service.running && h.service.hasSources,
                     "starting reads every source at once")
        h.answer()
        suite.expect(h.service.items.map(\.title) == ["From A", "Story"] && !h.service.loading
                        && h.service.failedHosts == ["c.example"] && h.service.lastRefresh == h.now,
                     "the sources that answered show, newest first, and the one that did not is named by its host")
        h.requests = []
        h.service.pageVisible = true
        suite.expect(h.requests.isEmpty, "opening the page right after a reading does not read again")
        h.service.pageVisible = false
        h.now = h.now.addingTimeInterval(4 * 60)
        h.service.pageVisible = true
        suite.expect(h.requests.isEmpty, "nor does opening it four minutes later")
        h.service.pageVisible = false
        h.now = h.now.addingTimeInterval(60)
        h.service.pageVisible = true
        suite.expect(h.requests == [hn, a, c], "opening the page five minutes after the reading reads again, once")
        h.answers[c] = .data(Data("<rss><channel><item><title>From C</title><link>https://c.example/1</link></item></channel></rss>".utf8))
        h.answers[hn] = .data(Data("<html>".utf8))
        h.answer()
        suite.expect(h.service.items.map(\.title) == ["From A", "Story", "From C"]
                        && h.service.failedHosts == [NotchNewsSupport.hackerNewsName],
                     "an answer that is not the search's is a failure of that source alone, and what it last gave stays")
        h.requests = []
        h.service.refreshNow()
        suite.expect(h.requests == [hn, a, c], "trying again reads at once, however soon after the reading that failed")
        suite.expect(h.service.loading && h.service.failedHosts == [NotchNewsSupport.hackerNewsName],
                     "and the failure, with its button, stays while it does")
        h.service.refreshNow()
        suite.expect(h.requests.count == 3, "a reading under way is not doubled")

        suite.expect(h.cancelled.isEmpty, "a reading left alone is never cut short")
        h.service.pause()
        suite.expect(h.service.paused && !h.service.loading && h.service.items.count == 3,
                     "pausing with the island keeps what was read and forgets the reading under way")
        suite.expect(h.cancelled == [hn, a, c], "and its requests end there, with none left on the network behind a locked Mac")
        h.cancelled = []
        h.answer()
        suite.expect(h.service.items.map(\.title) == ["From A", "Story", "From C"],
                     "an answer that arrives while paused is dropped")
        h.requests = []
        h.service.syncWithPreferences()
        suite.expect(!h.service.paused && h.requests == [hn, a, c],
                     "back, the island reads again at once: the reading it cut short gave nothing")
        h.answer()
        h.requests = []
        h.service.pause()
        h.service.syncWithPreferences()
        suite.expect(h.requests.isEmpty, "resuming soon after a finished reading does not read again")
        h.now = h.now.addingTimeInterval(4 * 60)
        h.service.pause()
        h.service.syncWithPreferences()
        suite.expect(h.requests.isEmpty, "nor does resuming four minutes after it")
        h.now = h.now.addingTimeInterval(60)
        h.service.pause()
        h.service.syncWithPreferences()
        suite.expect(h.requests == [hn, a, c], "resuming five minutes after it does, once")
        h.answer()
        h.requests = []
        h.service.pause()
        defaults.set("https://c.example/rss", forKey: DefaultsKey.notchNewsFeeds)
        h.service.syncWithPreferences()
        suite.expect(h.requests == [hn, c], "sources changed while the island was away are read once it is back")
        h.answer()

        h.requests = []
        for typed in ["https://n", "https://news.co", "https://news.com/feed"] {
            defaults.set("https://a.example/feed\n" + typed, forKey: DefaultsKey.notchNewsFeeds)
            h.service.syncWithPreferences()
        }
        suite.expect(h.requests.isEmpty && h.service.loading,
                     "an address still being typed is not asked for, nor is the one its first letters spell")
        h.settle()
        suite.expect(h.requests == [hn, a, URL(string: "https://news.com/feed")!],
                     "once the typing stops, the sources are read a single time")
        h.answer()

        h.requests = []
        defaults.set("https://a.example/feed", forKey: DefaultsKey.notchNewsFeeds)
        h.service.syncWithPreferences()
        h.settle()
        suite.expect(h.requests == [hn, a], "a changed feed list is read soon after, without the feed removed")
        h.answer()
        suite.expect(h.service.items.map(\.title) == ["From A", "Story"] && h.service.failedHosts == [NotchNewsSupport.hackerNewsName],
                     "the removed feed's headlines go with it")
        let whole = h.answers
        h.answers = [:]
        h.service.refreshNow()
        h.answer()
        suite.expect(h.service.items.map(\.title) == ["From A", "Story"]
                        && h.service.failedHosts == [NotchNewsSupport.hackerNewsName, "a.example"],
                     "with no network at all the page keeps its headlines and names what it could not read")
        defaults.set("https://a.example/feed\nhttps://a.example/other", forKey: DefaultsKey.notchNewsFeeds)
        h.service.syncWithPreferences()
        h.settle()
        h.answer()
        suite.expect(h.service.failedHosts == [NotchNewsSupport.hackerNewsName, "a.example"],
                     "two feeds of one site that did not answer name it once")
        h.answers = whole

        defaults.set(false, forKey: DefaultsKey.notchNewsHackerNews)
        defaults.set("", forKey: DefaultsKey.notchNewsFeeds)
        h.requests = []
        h.service.syncWithPreferences()
        suite.expect(h.requests.isEmpty && !h.service.hasSources && h.service.items.isEmpty && h.service.failedHosts.isEmpty,
                     "without a source nothing is asked and nothing is shown")

        defaults.set(true, forKey: DefaultsKey.notchNewsHackerNews)
        h.service.syncWithPreferences()
        h.answers[hn] = .data(Data("{\"hits\":[]}".utf8))
        h.answer()
        suite.expect(h.service.failedHosts.isEmpty, "a reading every source answered leaves nothing to try again")
        h.service.refreshNow()
        suite.expect(h.service.loading && h.cancelled.isEmpty, "an answered reading has nothing left to end")
        defaults.set(false, forKey: AppFeature.notchNews.availabilityKey)
        h.requests = []
        h.service.syncWithPreferences()
        suite.expect(h.cancelled == [hn], "turning the feature off ends the requests under way")
        h.service.pageVisible = true
        h.service.refreshNow()
        suite.expect(!h.service.running && h.requests.isEmpty && h.service.items.isEmpty && h.service.lastRefresh == nil
                        && !h.service.hasSources,
                     "turning the feature off stops the reading, makes no request and keeps nothing")
        h.service.stop()
        off.service.stop()
    }

    /// The resting island's headline: which story, on how many lines, how
    /// wide its wings are and what a click on it opens.
    static func restingHeadlineContracts(_ suite: TestSuite) {
        func story(_ id: Int) -> NotchNewsItem {
            NotchNewsItem(title: "S\(id)", link: URL(string: "https://s.example/\(id)")!, source: NotchNewsSupport.hackerNewsName,
                          date: nil, discussion: NotchNewsSupport.hackerNewsDiscussion(id: String(id)))
        }
        let post = NotchNewsItem(title: "Post", link: URL(string: "https://blog.example/post")!, source: "Blog", date: nil)
        let now = Date(timeIntervalSince1970: 1_798_000_000)
        suite.expect(NotchNewsSupport.restingStories([post, story(2), post, story(1)], at: now) == [story(2), story(1)]
                        && NotchNewsSupport.restingStories([post], at: now).isEmpty && NotchNewsSupport.restingStories([], at: now).isEmpty,
                     "the island rests with Hacker News stories only, those without a rank in the page's order")
        func ranked(_ id: Int, _ points: Int?, hours: Double?) -> NotchNewsItem {
            NotchNewsItem(title: "R\(id)", link: URL(string: "https://s.example/\(id)")!, source: NotchNewsSupport.hackerNewsName,
                          date: hours.map { now.addingTimeInterval(-$0 * 3600) }, points: points,
                          discussion: NotchNewsSupport.hackerNewsDiscussion(id: String(id)))
        }
        func top(_ items: [NotchNewsItem]) -> [String] { NotchNewsSupport.restingStories(items, at: now).map(\.title) }
        // 5.5 against 4.8: another exponent on either side would swap them.
        suite.expect(top([ranked(1, 400, hours: 4), ranked(2, 100, hours: 1)]) == ["R2", "R1"]
                        && top([ranked(1, 300, hours: 10), ranked(2, 100, hours: 1), ranked(3, 1000, hours: 3)]) == ["R3", "R2", "R1"],
                     "votes rank a story against its age, as Hacker News' front page does")
        suite.expect(top([ranked(1, 100, hours: 1), ranked(2, 50, hours: -5)]) == ["R2", "R1"],
                     "a story dated ahead of the clock counts as new")
        suite.expect(top([ranked(1, nil, hours: 1), ranked(2, 900, hours: nil), ranked(3, 1, hours: 1), ranked(4, 0, hours: 2),
                          ranked(5, .min, hours: 1)]) == ["R3", "R4", "R5", "R1", "R2"],
                     "a story without points or a date follows every ranked one, and equal ranks keep the page's order")
        suite.expect(top((1...9).map { ranked($0, $0 * 100, hours: 2) }) == ["R9", "R8", "R7", "R6", "R5"]
                        && top((1...3).map { ranked($0, $0 * 100, hours: 2) }) == ["R3", "R2", "R1"],
                     "the five best are kept, or as many as there are")

        suite.expect([0, 25, 27.9].allSatisfy { NotchNewsSupport.restingHeadlineLines(stripHeight: $0) == 1 }
                        && [28, 33, 38].allSatisfy { NotchNewsSupport.restingHeadlineLines(stripHeight: $0) == 2 },
                     "a headline takes two lines where the strip is high enough to show both, else one")

        func details(_ points: Int?, hours: Double?, strip: CGFloat = 33, _ language: AppLanguage = .enUS) -> [String?] {
            let story = NotchNewsItem(title: "D", link: URL(string: "https://s.example/d")!, source: NotchNewsSupport.hackerNewsName,
                                      date: hours.map { Date(timeIntervalSinceNow: -$0 * 3600 - 5) }, points: points)
            let details = NotchNewsSupport.restingDetails(of: story, stripHeight: strip, language: language)
            return [details.points, details.age]
        }
        suite.expect(details(1201, hours: 18) == ["1201 points", "18 hr. ago"] && details(446, hours: 16, .de) == ["446 Punkte", "vor 16 Std."],
                     "beside the mark stand the story's points and its age, in the app's language")
        suite.expect(details(nil, hours: 18) == [nil, "18 hr. ago"] && details(446, hours: nil) == ["446 points", nil]
                        && details(nil, hours: nil) == [nil, nil],
                     "a story without points shows its age alone, and one without a date its points alone")
        suite.expect(details(446, hours: 16, strip: 27.9) == ["446 points", nil] && details(nil, hours: 16, strip: 27.9) == [nil, "16 hr. ago"]
                        && details(446, hours: 16, strip: 28) == ["446 points", "16 hr. ago"],
                     "a strip with room for one line keeps the points")
        suite.expect([24, 28, 30, 33, 38].map { NotchNewsSupport.restingMarkSide(stripHeight: $0) } == [14, 18, 20, 20, 20],
                     "the mark keeps five points above and below it, up to its full size")

        func index(_ seconds: TimeInterval, _ count: Int) -> Int? {
            NotchNewsSupport.restingIndex(at: Date(timeIntervalSince1970: seconds), count: count)
        }
        suite.expect(index(0, 0) == nil && index(0, 3) == 0 && index(59.9, 3) == 0 && index(60, 3) == 1 && index(179, 3) == 2
                        && index(180, 3) == 0 && index(-1, 3) == 2 && index(1_798_000_000, 1) == 0,
                     "the story shown follows the clock, a minute each, and comes round again")
        suite.expect((0..<600).allSatisfy { index(1_798_000_020 + Double($0) / 10, 7) == index(1_798_000_020, 7) },
                     "within a minute every display and both wings read the same story")

        let rooms: [(CGFloat?, CGFloat)] = [(nil, 0), (0, 0), (43, 0), (44, 44), (72, 44), (95, 44), (95.9, 44), (96, 96), (100, 100),
                                           (120, 120), (400, 120)]
        for (room, wing) in rooms {
            let geometry = NotchGeometry(screen: CGRect(x: 0, y: 0, width: 1512, height: 982), safeAreaTop: 33, cameraWidth: 185,
                                         menuBarHeight: 33, compactSideRoom: room)
            let name = room.map { "\(Int($0))" } ?? "no"
            suite.expect(NotchNewsSupport.restingWingWidth(room: room) == wing && geometry.restingWingWidth(with: .news) == wing
                            && geometry.collapsed(with: .news).width == geometry.cameraWidth + wing * 2
                            && geometry.restingSize(showsContent: true, with: .news) == geometry.collapsed(with: .news),
                         "with \(name) points of room a headline's wings are \(Int(wing)) wide")
            let narrow: CGFloat = (room ?? 0) >= 44 ? 44 : 0
            suite.expect(NotchIdleContent.allCases.filter { $0 != .news }.allSatisfy {
                geometry.restingWingWidth(with: $0) == narrow && geometry.restingWingWidth == narrow
                    && geometry.collapsed(with: $0) == geometry.collapsed
                    && geometry.restingSize(showsContent: true, with: $0) == geometry.restingSize(showsContent: true)
                    && geometry.restingSize(showsContent: false, with: $0) == geometry.restingSize(showsContent: false)
            }, "and every other resting choice keeps its \(Int(narrow)) points (\(name) points of room)")
        }
        suite.expect(NotchNewsSupport.restingWingWidth(room: .infinity) == 120 && NotchNewsSupport.restingWingWidth(room: -5) == 0,
                     "room without a limit or below nothing is still a sane wing")

        suite.expect(NotchSupport.closedClickModule(activity: nil, restsWithNews: true, opensActivity: true) == .news
                        && NotchSupport.closedClickModule(activity: .timer, restsWithNews: true, opensActivity: true) == .timer
                        && NotchSupport.closedClickModule(activity: nil, restsWithNews: false, opensActivity: true) == nil
                        && NotchSupport.closedClickModule(activity: .music, restsWithNews: false, opensActivity: true) == .music,
                     "a click on the resting headline opens News, and a live activity still wins")
        suite.expect(NotchSupport.closedClickModule(activity: nil, restsWithNews: true, opensActivity: false) == nil
                        && NotchSupport.closedClickModule(activity: .timer, restsWithNews: true, opensActivity: false) == nil,
                     "with opening the visible activity off, the headline opens nothing of its own either")

        let defaults = UserDefaults.standard
        let saved = [DefaultsKey.notchEnabled, DefaultsKey.notchNewsHackerNews, DefaultsKey.notchNewsHackerNewsMinPoints,
                     DefaultsKey.notchNewsFeeds, DefaultsKey.notchHiddenModules, AppFeature.notchNews.availabilityKey,
                     AppFeature.notch.availabilityKey]
            .map { ($0, defaults.object(forKey: $0)) }
        defer { for (key, value) in saved { defaults.set(value, forKey: key) } }
        defaults.set(true, forKey: AppFeature.notch.availabilityKey)
        defaults.set(true, forKey: AppFeature.notchNews.availabilityKey)
        defaults.set(true, forKey: DefaultsKey.notchEnabled)
        defaults.set(true, forKey: DefaultsKey.notchNewsHackerNews)
        defaults.set(150, forKey: DefaultsKey.notchNewsHackerNewsMinPoints)
        defaults.set("https://a.example/feed", forKey: DefaultsKey.notchNewsFeeds)
        defaults.set("", forKey: DefaultsKey.notchHiddenModules)
        let hn = NotchNewsSupport.hackerNewsURL(minPoints: 150)
        let a = URL(string: "https://a.example/feed")!
        func stories(_ ids: ClosedRange<Int>) -> NotchNewsFetchResult {
            .data(Data(("{\"hits\":[" + ids.map { "{\"objectID\":\"\($0)\",\"title\":\"S\($0)\",\"url\":\"https://s.example/\($0)\"}" }
                .joined(separator: ",") + "]}").utf8))
        }
        func posts(_ ids: ClosedRange<Int>) -> NotchNewsFetchResult {
            .data(Data(("<rss><channel><title>A</title>" + ids.map { "<item><title>P\($0)</title><link>https://a.example/\($0)</link></item>" }
                .joined() + "</channel></rss>").utf8))
        }
        let h = Harness()
        /// Reads again as the refresh button would.
        func read() {
            h.service.refreshNow()
            h.answer()
        }
        func shown() -> [String] { h.service.restingStories.map(\.title) }
        h.answers[hn] = .failed
        h.answers[a] = posts(1...1)
        h.service.syncWithPreferences()
        suite.expect(shown().isEmpty, "before the first reading there is no headline")
        h.answer()
        suite.expect(shown().isEmpty && h.service.items.count == 1, "a feed's headlines alone are not rested with")
        h.answers[hn] = stories(1...3)
        h.answers[a] = posts(1...2)
        read()
        suite.expect(shown() == ["S1", "S2", "S3"] && h.service.items.count == 5,
                     "the stories read are the ones shown, without the feed's")
        h.service.pageVisible = true
        h.service.pageVisible = false
        suite.expect(shown() == ["S1", "S2", "S3"], "looking at the page changes nothing at rest")
        h.answers[hn] = .failed
        read()
        suite.expect(shown() == ["S1", "S2", "S3"] && h.service.items.count == 5
                        && h.service.failedHosts == [NotchNewsSupport.hackerNewsName],
                     "a reading that fails keeps the last stories, at rest as on the page")
        h.service.pause()
        h.service.syncWithPreferences()
        suite.expect(shown() == ["S1", "S2", "S3"], "and so does the island being away")
        h.answers[hn] = stories(2...5)
        read()
        suite.expect(shown() == ["S2", "S3", "S4", "S5"], "the next reading that answers replaces them")
        // Thirty dated feed posts fill the page ahead of the undated stories.
        let stamp = ISO8601DateFormatter().string(from: h.now)
        h.answers[a] = .data(Data(("<rss><channel><title>A</title>" + (1...30).map {
            "<item><title>P\($0)</title><link>https://a.example/\($0)</link><pubDate>\(stamp)</pubDate></item>"
        }.joined() + "</channel></rss>").utf8))
        read()
        suite.expect(h.service.items.count == NotchNewsSupport.maxItems && h.service.items.allSatisfy { $0.discussion == nil }
                        && shown() == ["S2", "S3", "S4", "S5"],
                     "feeds that fill the page do not take the headline from the resting island")
        h.answers[a] = posts(1...2)
        read()

        defaults.set(false, forKey: DefaultsKey.notchNewsHackerNews)
        h.service.syncWithPreferences()
        suite.expect(shown().isEmpty, "Hacker News switched off shows no story from that moment")
        h.answer()
        defaults.set(true, forKey: DefaultsKey.notchNewsHackerNews)
        h.service.syncWithPreferences()
        suite.expect(shown().isEmpty, "and back on, none until it is read again")
        h.answer()
        suite.expect(shown() == ["S2", "S3", "S4", "S5"], "then they are back")
        // Newest first on the page; at rest the best five of the same reading.
        let start = Int(h.now.timeIntervalSince1970)
        h.answers[hn] = .data(Data(("{\"hits\":[" + (1...7).map {
            "{\"objectID\":\"\($0)\",\"title\":\"S\($0)\",\"url\":\"https://s.example/\($0)\",\"points\":\($0 * 200),\"created_at_i\":\(start - $0 * 600)}"
        }.joined(separator: ",") + "]}").utf8))
        h.answers[a] = .failed
        read()
        suite.expect(shown() == ["S7", "S6", "S5", "S4", "S3"]
                        && h.service.items.filter { $0.discussion != nil }.map(\.title) == (1...7).map { "S\($0)" },
                     "a reading rests the island with its five best stories, and the page keeps the newest first")
        h.service.stop()
        suite.expect(shown().isEmpty && h.service.items.isEmpty, "turned off, no story is kept")
    }

    /// Hacker News as what the closed island rests with: there only while the
    /// page is read and its Hacker News source is on, and waiting otherwise.
    static func restingContracts(_ suite: TestSuite) {
        suite.expect(NotchIdleContent.allCases.map(\.rawValue) == ["none", "battery", "music", "agents", "news"]
                        && Defaults.registeredDefaults[DefaultsKey.notchNewsHackerNews] as? Bool == true,
                     "Hacker News comes last among the resting choices, and the saved ones keep their names")
        let defaults = UserDefaults.standard
        let keys = [DefaultsKey.notchEnabled, DefaultsKey.notchNewsHackerNews, DefaultsKey.notchHiddenModules,
                    DefaultsKey.notchIdleContent, AppFeature.notchNews.availabilityKey, AppFeature.notch.availabilityKey]
        let saved = keys.map { ($0, defaults.object(forKey: $0)) }
        defer { for (key, value) in saved { defaults.set(value, forKey: key) } }
        func allOn() {
            defaults.set(true, forKey: AppFeature.notch.availabilityKey)
            defaults.set(true, forKey: AppFeature.notchNews.availabilityKey)
            defaults.set(true, forKey: DefaultsKey.notchEnabled)
            defaults.set(true, forKey: DefaultsKey.notchNewsHackerNews)
            defaults.set("", forKey: DefaultsKey.notchHiddenModules)
        }
        allOn()
        defaults.set(NotchIdleContent.news.rawValue, forKey: DefaultsKey.notchIdleContent)
        suite.expect(NotchSupport.canRest(with: .news) && NotchSupport.idleContent() == .news
                        && NotchSupport.visibleIdleContent(isPlaying: false) == .news,
                     "with the page read and Hacker News on, the island can rest with it")
        let off: [(String, () -> Void)] = [
            ("the island off", { defaults.set(false, forKey: DefaultsKey.notchEnabled) }),
            ("News uninstalled", { defaults.set(false, forKey: AppFeature.notchNews.availabilityKey) }),
            ("the News page hidden", { defaults.set("news", forKey: DefaultsKey.notchHiddenModules) }),
            ("Hacker News switched off", { defaults.set(false, forKey: DefaultsKey.notchNewsHackerNews) }),
        ]
        for (name, change) in off {
            change()
            suite.expect(!NotchSupport.canRest(with: .news) && NotchSupport.idleContent() == .none
                            && defaults.string(forKey: DefaultsKey.notchIdleContent) == "news",
                         "with \(name) the island rests with nothing, and the choice stays saved")
            allOn()
            suite.expect(NotchSupport.idleContent() == .news, "and it is back once \(name) is undone")
        }
        defaults.set(NotchIdleContent.none.rawValue, forKey: DefaultsKey.notchIdleContent)
        suite.expect(NotchSupport.canRest(with: .news) && NotchSupport.idleContent() == .none,
                     "being able to rest with Hacker News does not choose it")
    }

    static func linkContracts(_ suite: TestSuite) {
        suite.expect(NotchNewsSupport.allowsLink(URL(string: "https://example.com/a")!)
                        && NotchNewsSupport.allowsLink(URL(string: "http://example.com/a")!)
                        && !NotchNewsSupport.allowsLink(URL(string: "file:///etc/hosts")!)
                        && !NotchNewsSupport.allowsLink(URL(string: "x-apple.systempreferences:com.apple.preference")!),
                     "only a web page is handed to the browser")
    }
}
