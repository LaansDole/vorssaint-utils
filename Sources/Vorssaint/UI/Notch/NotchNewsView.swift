// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AppKit
import SwiftUI

/// The sources: Hacker News with its bar, and the feeds one per line.
struct NotchNewsSettingsControls: View {
    @ObservedObject private var l10n = L10n.shared
    @AppStorage(DefaultsKey.notchNewsHackerNews) private var hackerNews = true
    @AppStorage(DefaultsKey.notchNewsHackerNewsMinPoints) private var minPoints = NotchNewsSupport.defaultMinPoints
    @AppStorage(DefaultsKey.notchNewsFeeds) private var feeds = ""
    private var text: NotchNewsStrings { FeatureStrings.notchNews(l10n.language) }

    var body: some View {
        let list = NotchNewsSupport.feeds(from: feeds)
        VStack(alignment: .leading, spacing: 10) {
            Toggle(text.hackerNews, isOn: $hackerNews)
            Text(text.hackerNewsHint).font(.caption).foregroundStyle(.secondary)
            if hackerNews {
                Stepper("\(text.minPoints): \(NotchNewsSupport.clampedMinPoints(minPoints))", value: $minPoints,
                        in: NotchNewsSupport.minPointsRange, step: NotchNewsSupport.minPointsStep)
            }
            Text(text.feeds)
            PlainTextEditor(text: $feeds)
                .frame(minHeight: 64)
                .overlay(RoundedRectangle(cornerRadius: 6, style: .continuous).strokeBorder(Color.primary.opacity(0.12)))
                .accessibilityLabel(text.feeds)
            Text(text.feedsHint).font(.caption).foregroundStyle(.secondary)
            ForEach(list.rejected, id: \.self) { line in
                Text(text.rejected(line)).font(.caption).foregroundStyle(.orange)
            }
            if list.overLimit > 0 {
                Text(text.overLimit(list.overLimit)).font(.caption).foregroundStyle(.orange)
            }
        }
        .onChange(of: hackerNews) { NotchService.shared.syncWithPreferences() }
        .onChange(of: minPoints) { NotchService.shared.syncWithPreferences() }
        .onChange(of: feeds) { NotchService.shared.syncWithPreferences() }
    }
}

/// The Hacker News story the resting island shows this minute, handed to
/// what draws it. The story follows the clock, so both wings and every
/// display change together, with a short cross-fade.
private struct NotchNewsRestingStory<Content: View>: View {
    @ObservedObject private var news = NotchNewsService.shared
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ViewBuilder let content: (NotchNewsItem?) -> Content

    var body: some View {
        let interval = NotchNewsSupport.restingInterval
        // Ticks on the clock's own minutes, where the story changes.
        let start = Date(timeIntervalSince1970: (Date.now.timeIntervalSince1970 / interval).rounded(.down) * interval)
        TimelineView(.periodic(from: start, by: interval)) { context in
            let stories = news.restingStories
            let story = NotchNewsSupport.restingIndex(at: context.date, count: stories.count).map { stories[$0] }
            ZStack { content(story).id(story?.id).transition(.opacity) }
                .animation(reduceMotion ? nil : .easeInOut(duration: 0.2), value: story?.id)
        }
    }
}

enum NotchNewsResting {
    static let font = NSFont.systemFont(ofSize: 10, weight: .medium)
    static let markSide: CGFloat = 11
    /// Between the mark and the words after it.
    static let markGap: CGFloat = 5
    /// Between the words and the camera, the same on both sides of it.
    static let cameraGap: CGFloat = 6

    static func width(_ text: String) -> CGFloat {
        (text as NSString).size(withAttributes: [.font: font]).width.rounded(.up)
    }

    /// Hacker News' own mark, always at full strength.
    static var mark: some View {
        RoundedRectangle(cornerRadius: 2.5).fill(Color(.sRGB, red: 1, green: 0.4, blue: 0))
            .frame(width: markSide, height: markSide)
            .overlay(Text(verbatim: "Y").font(.system(size: 8, weight: .bold)).foregroundStyle(.white))
    }

    static func headline(_ text: String) -> some View {
        Text(verbatim: text).font(Font(font as CTFont)).foregroundStyle(.white).lineLimit(1)
    }

    /// A story's points, smaller than its words.
    static func points(_ text: String) -> some View {
        Text(verbatim: text).font(.system(size: 9, weight: .medium)).monospacedDigit()
            .lineLimit(1).minimumScaleFactor(0.9)
    }
}

/// One wing of the closed island resting with Hacker News. A headline reads
/// across the camera: the mark and its first words on the left, the rest on
/// the right, each against the camera so the gap is the camera alone. One
/// that fits on the left leaves the right wing its points. In a wing too
/// narrow for words, the mark and the points. Before the first reading, the
/// mark alone.
struct NotchNewsRestingWing: View {
    let leading: Bool
    let wing: CGFloat
    /// What the wing keeps clear at the island's end, past its shoulder.
    let edgeInset: CGFloat
    @ObservedObject private var l10n = L10n.shared

    /// What the left wing has for words.
    private var leftRoom: CGFloat {
        max(0, wing - edgeInset - NotchNewsResting.markSide - NotchNewsResting.markGap - NotchNewsResting.cameraGap)
    }

    var body: some View {
        NotchNewsRestingStory { story in
            content(story)
                // The headline is read once, from the left wing.
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(story?.title ?? NotchNewsSupport.hackerNewsName)
                .accessibilityHidden(!leading)
        }
    }

    @ViewBuilder private func content(_ story: NotchNewsItem?) -> some View {
        if wing < NotchNewsSupport.restingHeadlineWing {
            // Both keep off the camera's edge, as the words of a headline do.
            if leading {
                NotchNewsResting.mark.padding(.leading, edgeInset).padding(.trailing, NotchNewsResting.cameraGap)
            } else if let points = story?.points {
                NotchNewsResting.points(String(points)).foregroundStyle(.white)
                    .padding(.trailing, edgeInset).padding(.leading, NotchNewsResting.cameraGap)
            }
        } else {
            let halves = NotchNewsSupport.restingSplit(story?.title ?? "", width: leftRoom, measure: NotchNewsResting.width)
            HStack(spacing: 0) {
                if leading {
                    NotchNewsResting.mark
                    Spacer(minLength: NotchNewsResting.markGap)
                    NotchNewsResting.headline(halves.left).minimumScaleFactor(0.9)
                } else {
                    if let points = NotchNewsSupport.restingPoints(of: story, rest: halves.right) {
                        NotchNewsResting.points(FeatureStrings.notchNews(l10n.language).points(points))
                            .foregroundStyle(.white.opacity(0.7))
                    } else {
                        NotchNewsResting.headline(halves.right).truncationMode(.tail)
                    }
                    Spacer(minLength: 0)
                }
            }
            .padding(leading ? .leading : .trailing, edgeInset)
            .padding(leading ? .trailing : .leading, NotchNewsResting.cameraGap)
            .frame(width: wing)
        }
    }
}

/// The capsule of a Mac without a camera housing resting with Hacker News:
/// the mark and the headline on one line, cut at the capsule's end.
struct NotchNewsRestingCapsule: View {
    var body: some View {
        NotchNewsRestingStory { story in
            HStack(spacing: NotchNewsResting.markGap) {
                NotchNewsResting.mark
                if let story { NotchNewsResting.headline(story.title).truncationMode(.tail) }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(story?.title ?? NotchNewsSupport.hackerNewsName)
        }
    }
}

/// The page: the headlines, newest first, each a link to its page and,
/// from Hacker News, to its discussion.
struct NotchNewsView: View {
    let size: CGSize
    @ObservedObject private var news = NotchNewsService.shared
    @ObservedObject private var l10n = L10n.shared
    @Environment(\.notchSettingsPreview) private var preview
    private var text: NotchNewsStrings { FeatureStrings.notchNews(l10n.language) }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if !news.hasSources {
                NotchEmptyView(symbol: NotchModule.news.symbol, message: text.noSources) {
                    NotchPillButton(title: text.openSettings, prominent: true) {
                        NotchService.shared.openSettings(showing: .news)
                    }
                }
            } else if news.items.isEmpty, news.loading {
                NotchEmptyView(symbol: NotchModule.news.symbol, message: text.loading)
            } else if news.items.isEmpty {
                NotchEmptyView(symbol: NotchModule.news.symbol, message: failures ?? text.noHeadlines)
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 0) {
                        if let failures {
                            Text(failures).font(.caption).foregroundStyle(.orange).lineLimit(2)
                                .padding(.horizontal, Self.rowInset).padding(.bottom, 6)
                        }
                        ForEach(news.items) { item in
                            // A hairline between stories, none above the first.
                            if item.id != news.items.first?.id {
                                Rectangle().fill(.white.opacity(0.1)).frame(height: 1)
                                    .padding(.horizontal, Self.rowInset)
                            }
                            row(item)
                        }
                    }
                }
                .scrollIndicators(.automatic)
                .notchScrollEdgeFade()
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .notchBand(trailing: {
            if news.hasSources {
                NotchIconButton(symbol: "arrow.clockwise", title: text.refresh) { news.refreshNow() }
                    .disabled(news.loading)
            }
        })
        .onAppear { if !preview { news.pageVisible = true } }
        .onDisappear { if !preview { news.pageVisible = false } }
    }

    /// Every source that did not answer, by host, on one line.
    private var failures: String? {
        news.failedHosts.isEmpty ? nil : text.loadFailed(news.failedHosts.joined(separator: ", "))
    }

    /// What a row keeps clear on each side, the hairlines with it.
    private static let rowInset: CGFloat = 8
    private static let rowPadding: CGFloat = 7

    private func row(_ item: NotchNewsItem) -> some View {
        HStack(alignment: .top, spacing: 4) {
            Button {
                news.open(item.link)
            } label: {
                VStack(alignment: .leading, spacing: 3) {
                    Text(item.title).font(.system(size: 12, weight: .medium)).lineLimit(2)
                        .multilineTextAlignment(.leading)
                    let detail = detail(item)
                    if !detail.isEmpty {
                        Text(detail).font(.system(size: 10)).foregroundStyle(.white.opacity(0.5)).lineLimit(1)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, Self.rowInset).padding(.vertical, Self.rowPadding)
                .contentShape(Rectangle())
            }
            .buttonStyle(NotchButtonStyle(cornerRadius: 8, lifts: false))
            .help(item.link.absoluteString)
            if let discussion = item.discussion { discussionButton(item, discussion) }
        }
    }

    /// The story's discussion: the bubble with how many comments it has,
    /// level with the title's first line.
    private func discussionButton(_ item: NotchNewsItem, _ discussion: URL) -> some View {
        Button {
            news.open(discussion)
        } label: {
            HStack(spacing: 3) {
                Image(systemName: "bubble.left").font(.system(size: 11, weight: .medium))
                if let comments = item.comments {
                    Text(verbatim: String(comments)).font(.system(size: 10, weight: .medium)).monospacedDigit().lineLimit(1)
                }
            }
            .foregroundStyle(.white.opacity(0.55))
            .padding(.horizontal, 7)
            // The bubbles line up down the list whatever each count's width.
            .frame(minWidth: 48, minHeight: 28, alignment: .leading)
            .contentShape(RoundedRectangle(cornerRadius: 9, style: .continuous))
        }
        .buttonStyle(NotchButtonStyle(cornerRadius: 9))
        .help(text.discussion)
        .accessibilityLabel(text.discussion)
        .accessibilityValue(item.comments.map(text.comments) ?? "")
    }

    /// Age and, from Hacker News, points, after the source when there are
    /// several to tell apart. The comments are on the discussion's button.
    private func detail(_ item: NotchNewsItem) -> String {
        var parts = news.showsSourceNames ? [item.source] : []
        if let date = item.date {
            parts.append(date.formatted(.relative(presentation: .named, unitsStyle: .abbreviated)
                .locale(l10n.language.formattingLocale())))
        }
        if let points = item.points { parts.append(text.points(points)) }
        return parts.joined(separator: " · ")
    }
}
