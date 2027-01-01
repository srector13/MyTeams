//
//  StatRowView.swift
//  myTeams
//
//  Created by Stephen Rector on 5/20/20.
//  Copyright © 2020 Stephen Rector. All rights reserved.
//

import SwiftUI

/// One comparison row of a game sheet's box score: the away side's figure
/// on the left and the home side's on the right, as the scoreboard reads,
/// with the statistic's name between them.
struct StatRowView: View {
    var title: String
    var homeStat: String
    var awayStat: String
    /// The sides' names, for VoiceOver; "home" and "away" when empty.
    var homeName: String = ""
    var awayName: String = ""

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        row
            // One element, read as "Total Yards, Raiders 437, Chiefs 399"
            // rather than three loose figures.
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilityText)
    }

    @ViewBuilder
    private var row: some View {
        if dynamicTypeSize.isAccessibilitySize {
            // A third of the width can't hold the title at these sizes: it
            // goes above, and the two figures share the row beneath it.
            VStack(spacing: Theme.Grid.half) {
                titleText

                HStack(spacing: Theme.Grid.x1) {
                    stat(awayStat, alignment: .leading)
                    stat(homeStat, alignment: .trailing)
                }
            }
        } else {
            HStack(spacing: Theme.Grid.x1) {
                stat(awayStat, alignment: .leading)

                titleText
                    .frame(minWidth: 0, maxWidth: .infinity, alignment: .center)

                stat(homeStat, alignment: .trailing)
            }
        }
    }

    private var accessibilityText: String {
        let away = awayName.isEmpty ? "away" : awayName
        let home = homeName.isEmpty ? "home" : homeName
        return "\(title), \(away) \(awayStat), \(home) \(homeStat)"
    }

    private var titleText: some View {
        Text(title)
            .font(Theme.Typography.label)
            .foregroundStyle(Theme.Palette.metadata)
            .multilineTextAlignment(.center)
    }

    /// A team's figure. One line, trimmed no further than 0.8 (D-4).
    private func stat(_ text: String, alignment: Alignment) -> some View {
        Text(text)
            .font(Theme.Typography.figure)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .frame(minWidth: 0, maxWidth: .infinity, alignment: alignment)
    }
}

/// Which colour is whose in the comparison rows' bars: a dot in each
/// team's accent beside its abbreviation, away first as the columns run.
/// Sits in the section's heading. Hidden from VoiceOver, since each row
/// names both sides itself.
struct StatLegend: View {
    var away: String
    var home: String
    var awayColor: Color
    var homeColor: Color

    @ScaledMetric(relativeTo: .caption) private var dotSize: CGFloat = Theme.Grid.x1

    var body: some View {
        HStack(spacing: Theme.Grid.x1) {
            entry(away, color: awayColor)
            entry(home, color: homeColor)
        }
        .accessibilityHidden(true)
    }

    private func entry(_ text: String, color: Color) -> some View {
        HStack(spacing: Theme.Grid.half) {
            Circle()
                .fill(color)
                .frame(width: dotSize, height: dotSize)
            Text(text)
                .font(Theme.Typography.label)
                .foregroundStyle(Theme.Palette.metadata)
                .lineLimit(1)
        }
    }
}

#Preview {
    VStack(alignment: .leading, spacing: Theme.Layout.headerToContent) {
        PageSectionHeader("Team Stats") {
            StatLegend(away: "LV", home: "KC", awayColor: .gray, homeColor: .red)
        }
        StatRowView(title: "Field Goals", homeStat: "10", awayStat: "20", homeName: "Chiefs", awayName: "Raiders")
            .padding(Theme.Layout.cardPadding)
            .contentCard()
    }
    .padding(Theme.Layout.cardPadding)
    .background(Theme.Surface.content)
}
