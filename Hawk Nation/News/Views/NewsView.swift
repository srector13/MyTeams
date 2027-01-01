//
//  NewsView.swift
//  Hawk Nation
//
//  Created by Stephen Rector on 2/6/20.
//  Copyright © 2020 Stephen Rector. All rights reserved.
//

import SwiftUI

/// The placeholder shown in a news list before it has loaded: a story
/// row's thumbnail and lines as skeleton blocks.
struct LoadingNewsView: View {
    @ScaledMetric(relativeTo: .headline) private var thumbnailSize = Theme.Layout.thumbnail
    @ScaledMetric(relativeTo: .headline) private var lineHeight: CGFloat = 16

    var body: some View {
        HStack(alignment: .top, spacing: Theme.Grid.x2) {
            LoadingView()
                .frame(width: thumbnailSize, height: thumbnailSize)
                .clipShape(Theme.Radius.smallShape)

            VStack(alignment: .leading, spacing: Theme.Grid.x1) {
                LoadingView()
                    .frame(height: lineHeight)
                LoadingView()
                    .frame(height: lineHeight)
                    .padding(.trailing, Theme.Grid.x5)
                LoadingView()
                    .frame(width: 120, height: lineHeight)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// One article in a team's news list, as a full story row
/// (`NewsStoryRow`): its thumbnail, the headline, the summary, and one
/// source line, with the team's crest where the list is a team's own.
///
/// The row sizes to its text (N-1). At accessibility text sizes the
/// thumbnail moves above the text, which then gets the row's full width.
struct NewsView: View {
    /// The thumbnail's side at the default text size, in points.
    static let baseThumbnailSize: CGFloat = Theme.Layout.largeThumbnail

    var article: News
    /// The team whose page lists the story, for its source line's crest
    /// and name; `nil` leaves the outlet and the story's age alone.
    var team: TeamRef? = nil
    /// The hairline under the row, which a list's last row leaves out.
    var showsDivider = true

    var body: some View {
        NewsStoryRow(
            headline: article.title,
            summary: article.articleDescription,
            imageURL: article.urlToImage,
            thumbnailSize: Self.baseThumbnailSize,
            showsDivider: showsDivider,
            action: nil
        ) {
            if let team {
                CrestByline(team: team.shortName, detail: TeamPageNews.byline(for: article)) { size in
                    TeamLogo(team: team, size: size)
                }
            } else {
                PlainByline(TeamPageNews.byline(for: article))
            }
        }
    }
}

#Preview {
    NewsView(
        article: News(
            author: "Motolani Alake",
            title: "Shakira celebrates Africa at the 2020 Super Bowl - Pulse Nigeria",
            articleDescription: "This edition was the 54th in history and it was decided when Kansas City Chiefs defeated the San Francisco 49ers, 31–20",
            url: URL(string: "https://www.pulse.ng")!,
            urlToImage: nil,
            publishedAt: .now,
            content: "testing",
            source: "ESPN"
        )
    )
    .environment(\.containerSize, CGSize(width: 390, height: 844))
}
