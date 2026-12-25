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

/// One wing of the closed island resting with Hacker News: its mark on the
/// left, fainter with nothing new, and on the right how many stories arrived
/// since the page was last looked at.
struct NotchNewsRestingWing: View {
    let leading: Bool
    @ObservedObject private var news = NotchNewsService.shared
    @ObservedObject private var l10n = L10n.shared

    var body: some View {
        let text = FeatureStrings.notchNews(l10n.language)
        if leading {
            RoundedRectangle(cornerRadius: 2.5).fill(Color(.sRGB, red: 1, green: 0.4, blue: 0))
                .frame(width: 11, height: 11)
                .overlay(Text(verbatim: "Y").font(.system(size: 8, weight: .bold)).foregroundStyle(.white))
                .opacity(news.unseenStoryCount == 0 ? 0.45 : 1)
                .accessibilityElement()
                .accessibilityLabel(text.restingTitle)
        } else if let label = NotchNewsSupport.restingCountLabel(news.unseenStoryCount) {
            Text(verbatim: label).font(.system(size: 9, weight: .medium)).monospacedDigit()
                .foregroundStyle(.white)
                .lineLimit(1)
                .accessibilityLabel(text.restingUnseen(news.unseenStoryCount))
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
                    LazyVStack(alignment: .leading, spacing: 4) {
                        if let failures {
                            Text(failures).font(.caption).foregroundStyle(.orange).lineLimit(2)
                                .padding(.horizontal, 8).padding(.bottom, 4)
                        }
                        ForEach(news.items) { row($0) }
                    }
                }
                .scrollIndicators(.automatic)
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

    private func row(_ item: NotchNewsItem) -> some View {
        HStack(alignment: .top, spacing: 6) {
            Button {
                news.open(item.link)
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title).font(.system(size: 12, weight: .medium)).lineLimit(2)
                        .multilineTextAlignment(.leading)
                    Text(detail(item)).font(.system(size: 10)).foregroundStyle(.secondary).lineLimit(1)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 8).padding(.vertical, 5)
                .contentShape(Rectangle())
            }
            .buttonStyle(NotchButtonStyle(cornerRadius: 8, lifts: false))
            .help(item.link.absoluteString)
            if let discussion = item.discussion {
                NotchIconButton(symbol: "bubble.left", title: text.discussion) { news.open(discussion) }
                    .padding(.top, 3)
            }
        }
    }

    /// Source, age and, from Hacker News, points and comments.
    private func detail(_ item: NotchNewsItem) -> String {
        var parts = [item.source]
        if let date = item.date {
            parts.append(date.formatted(.relative(presentation: .named, unitsStyle: .abbreviated)
                .locale(l10n.language.formattingLocale())))
        }
        if let points = item.points { parts.append(text.points(points)) }
        if let comments = item.comments { parts.append(text.comments(comments)) }
        return parts.joined(separator: " · ")
    }
}
