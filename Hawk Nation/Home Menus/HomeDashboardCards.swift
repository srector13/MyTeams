//
//  HomeDashboardCards.swift
//  myTeams
//
//  Created by Stephen Rector on 10/16/26.
//  Copyright © 2026 Stephen Rector. All rights reserved.
//

import SwiftUI

// The pieces of Home's sections (`HomeView`), each one of the shared kit's
// rows, tiles or cards filled from Home's model: a game's row in This
// Week, a favorite's tile in My Teams, a league game's score card and its
// row in the league's full list, a top performer's card, and a favorite's
// slice of its standings. Opaque content on the page; no glass.

/// A game Home opens a sheet for, and what it zooms from: the same game
/// can be in the hero and This Week, each its own source.
struct HomeGameSelection: Identifiable {
    let entry: HomeGame
    let sourceID: String

    var id: String { sourceID }
}

// MARK: - This Week

/// A favorite's game as a row of This Week: its day, the two teams away
/// over home with their scores once there are some, and where it stands
/// (`HomeFeed.agendaRow`). A button that opens the game's sheet, under the
/// identifier of what it is: `home.upcoming.<id>`, `home.live.<id>` or
/// `home.result.<id>`.
struct HomeAgendaRow: View {
    let entry: HomeGame
    let content: HomeAgendaRowContent
    /// Home's clock, which says whether the game's day is today.
    let now: Date
    let isLast: Bool
    let spokenLabel: String
    let action: @MainActor () -> Void

    /// The favorites that share a name and crest, and their codes.
    @Environment(\.teamTags) private var teamTags

    var body: some View {
        let game = entry.game
        let team = entry.team
        let isToday = Calendar.autoupdatingCurrent.isDate(game.dateAsDate, inSameDayAs: now)
        let favorite = MatchupLine(
            name: TeamTags.name(team.shortName, tag: teamTags[team.id]),
            score: content.favoriteScore,
            isEmphasized: content.favoriteEmphasized
        )
        let opponent = MatchupLine(
            name: game.opponent.isEmpty ? "TBD" : game.opponent,
            score: content.opponentScore,
            isEmphasized: content.opponentEmphasized
        )
        let favoriteSide: MatchupSide = content.favoriteIsHome ? .home : .away
        AgendaRow(
            dayLabel: isToday ? "Today" : game.dateAsDate.formatted(.dateTime.weekday(.abbreviated)),
            dayNumber: game.dateAsDate.formatted(.dateTime.day()),
            isToday: isToday,
            away: content.favoriteIsHome ? opponent : favorite,
            home: content.favoriteIsHome ? favorite : opponent,
            status: content.status,
            statusDetail: content.statusDetail,
            outcome: content.outcome,
            isLive: content.kind == .live,
            showsDivider: !isLast,
            accessibilityLabel: spokenLabel,
            identifier: content.kind.identifierPrefix + entry.id,
            action: action
        ) { side, size in
            if side == favoriteSide {
                TeamLogo(team: team, size: size)
            } else {
                HomeOpponentLogo(game: game, league: team.league, size: size)
            }
        }
    }
}

/// This Week's rows while the favorites' seasons load: two rows' worth of
/// placeholder.
struct HomeAgendaPlaceholder: View {
    var body: some View {
        VStack(spacing: 0) {
            ForEach(0..<2, id: \.self) { index in
                AgendaRow(
                    dayLabel: "Day",
                    dayNumber: "00",
                    away: MatchupLine(name: "Away team"),
                    home: MatchupLine(name: "Home team"),
                    status: "0:00 PM",
                    statusDetail: "TV",
                    showsDivider: index == 0
                ) { _, size in
                    LoadingViewCircle()
                        .frame(width: size, height: size)
                }
            }
        }
        .loadingPlaceholder()
    }
}

// MARK: - My Teams

/// A favorite's tile in My Teams: its crest and name, its record (or its
/// season's state before it has one), its rank and place, and its last
/// five results, or with none one line of where its season is. A button
/// that opens the team's tab. A placeholder of itself while its season
/// loads.
struct HomeTeamTile: View {
    let summary: HomeTeamSummary
    let action: @MainActor () -> Void

    /// The favorites that share a name and crest, and their codes.
    @Environment(\.teamTags) private var teamTags

    var body: some View {
        let team = summary.team
        let header = summary.header
        let tile = TeamTile(
            name: TeamTags.name(team.shortName, tag: teamTags[team.id]),
            fillHex: TeamColors.fillHex(for: team),
            figure: header.record ?? summary.headerStatusText,
            detail: summary.standingLine,
            accessibilityLabel: summary.accessibilityLabel,
            identifier: "home.myTeams.\(team.id)",
            action: action
        ) { size, colors in
            CutoutCrest(team: team, size: size, onHex: colors.fillHex)
        } foot: { colors in
            if header.form.isEmpty {
                TeamTileFootnote(text: summary.footText)
            } else {
                FormDots(
                    outcomes: header.form,
                    ink: colors.ink,
                    fill: colors.fill,
                    accessibilityLabel: header.formAccessibilityLabel ?? ""
                )
            }
        }
        .accessibilityHint("Opens the team's page.")
        if summary.status == .loading {
            tile
                .redacted(reason: .placeholder)
                .placeholderPulse()
        } else {
            tile
        }
    }
}

extension HomeTeamSummary {
    /// "Chiefs, ranked number 7, record 4 and 0, 1st in AFC West, last 5:
    /// won, won, lost, won, won, Next vs Chargers · Sun 3:25 PM": the tile
    /// read as one line, its record's dashes spoken.
    var accessibilityLabel: String {
        var parts = [team.shortName]
        if let pollRank, pollRank > 0 {
            parts.append("ranked number \(pollRank)")
        }
        if status == .loading {
            parts.append("Loading")
            return parts.joined(separator: ", ")
        }
        if let record = header.record {
            parts.append("record " + record.replacingOccurrences(of: "-", with: " and "))
        } else {
            parts.append(headerStatusText)
        }
        if let standing = header.standing {
            parts.append(standing)
        }
        if let form = header.formAccessibilityLabel {
            parts.append(form)
        }
        parts.append(footText)
        return parts.joined(separator: ", ")
    }
}

// MARK: - Around Your Leagues

/// A league game on its league's rail: the two teams away over home with
/// their scores, the side ahead or the winner picked out, and where it
/// stands on one line. A button that opens the game's sheet.
struct HomeLeagueScoreCard: View {
    let entry: HomeLeagueGame
    let now: Date
    let action: @MainActor () -> Void

    var body: some View {
        ScoreCard(
            away: MatchupLine(
                name: entry.awayTeam.shortName,
                score: entry.shownScore(entry.away),
                isEmphasized: entry.isEmphasized(entry.away)
            ),
            home: MatchupLine(
                name: entry.homeTeam.shortName,
                score: entry.shownScore(entry.home),
                isEmphasized: entry.isEmphasized(entry.home)
            ),
            status: HomeFeed.leagueCardStatus(of: entry, now: now),
            isLive: entry.phase == .live,
            accessibilityLabel: entry.accessibilityLabel(now: now),
            identifier: "home.leagues.game.\(entry.id)",
            action: action
        ) { side, size in
            TeamLogo(team: side == .away ? entry.awayTeam : entry.homeTeam, size: size)
        }
        .accessibilityHint("Opens the game.")
    }
}

/// A league's rail while its board loads: a score card's size, in
/// placeholder.
struct HomeLeagueScoreCardPlaceholder: View {
    var body: some View {
        ScoreCard(
            away: MatchupLine(name: "Away team", score: "00"),
            home: MatchupLine(name: "Home team", score: "00"),
            status: "Loading"
        ) { _, size in
            LoadingViewCircle()
                .frame(width: size, height: size)
        }
        .redacted(reason: .placeholder)
        .placeholderPulse()
        .accessibilityHidden(true)
    }
}

/// A league game in its league's full list: the away side over the home
/// side, each its crest, poll rank (college), short name and score, the
/// side ahead or the winner picked out; and where the game stands in one
/// column at the trailing end — "Live" by the dot over its stage, its
/// time over its day and broadcast, "Final" over its day
/// (`HomeFeed.leagueRowStatus`). The column is the same width on every
/// row with a score, so the scores line up down the list, and grows only
/// for a game to come, whose day and channel run longer; its first line
/// is never cut short. A favorite's game has a bar in the team's accent at
/// its leading edge and the star beside its name. At accessibility sizes
/// the status goes beneath the teams.
///
/// One element to VoiceOver: the button around it carries the game's
/// label (`HomeLeagueGame.accessibilityLabel(now:)`).
struct HomeLeagueGameRow: View {
    let entry: HomeLeagueGame
    let now: Date
    var showsDivider = true

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @ScaledMetric(relativeTo: .subheadline) private var crestSize: CGFloat = Theme.Layout.Crest.s
    @ScaledMetric(relativeTo: .subheadline) private var statusWidth: CGFloat = 96
    /// The widest the status column grows for a long day and channel,
    /// before that line gives way at its tail.
    @ScaledMetric(relativeTo: .subheadline) private var statusMaxWidth: CGFloat = 152

    private var stacksStatus: Bool { dynamicTypeSize.isAccessibilitySize }

    var body: some View {
        let status = HomeFeed.leagueRowStatus(of: entry, now: now)
        let layout = stacksStatus
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Theme.Grid.x1))
            : AnyLayout(HStackLayout(alignment: .center, spacing: Theme.Grid.x2))
        layout {
            VStack(alignment: .leading, spacing: Theme.Grid.half) {
                sideLine(entry.away, team: entry.awayTeam)
                sideLine(entry.home, team: entry.homeTeam)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            statusView(status)
        }
        .padding(.vertical, Theme.Grid.x1)
        .padding(.leading, entry.favorite == nil ? 0 : Theme.Grid.x1)
        .frame(maxWidth: .infinity, minHeight: Theme.Layout.Row.matchup, alignment: .leading)
        .background(alignment: .leading) {
            if let favorite = entry.favorite {
                Capsule()
                    .fill(TeamColors.accent(for: favorite))
                    .frame(width: Theme.Grid.half)
                    .padding(.vertical, Theme.Grid.x1)
            }
        }
        .contentShape(.rect)
        .overlay(alignment: .bottom) {
            if showsDivider {
                Divider()
            }
        }
    }

    /// One side: crest, rank, name and score.
    private func sideLine(_ competitor: ScoreboardCompetitor, team: TeamRef) -> some View {
        let score = entry.shownScore(competitor)
        let isEmphasized = entry.isEmphasized(competitor)
        // Once there are scores, the side not picked out steps back.
        let ink: Color = isEmphasized || score == nil ? Color.primary : Theme.Palette.metadata
        return HStack(spacing: Theme.Grid.x1) {
            TeamLogo(team: team, size: crestSize)
            if let badge = PollRanks.badge(rank: entry.rank(of: competitor)) {
                Text(badge)
                    .font(Theme.Typography.pill)
                    .foregroundStyle(Theme.Palette.metadata)
            }
            Text(team.shortName)
                .font(isEmphasized ? Theme.Typography.rowEmphasized : Theme.Typography.row)
                .foregroundStyle(ink)
                .lineLimit(stacksStatus ? nil : 1)
            if entry.isFavorite(competitor) {
                FollowedMarker()
            }
            Spacer(minLength: Theme.Grid.x1)
            if let score {
                Text(score)
                    .font(isEmphasized ? Theme.Typography.rowFigureLeading : Theme.Typography.rowFigureTrailing)
                    .foregroundStyle(ink)
            }
        }
    }

    /// Where the game stands: the line, the live dot before it, and the
    /// detail beneath in the metadata grey. The first line keeps its full
    /// width; only the detail may give way, at its tail.
    private func statusView(_ status: HomeLeagueStatus) -> some View {
        VStack(alignment: stacksStatus ? .leading : .trailing, spacing: 0) {
            HStack(spacing: Theme.Grid.half) {
                if status.isLive {
                    // The word says it too: never colour alone.
                    LiveDot()
                }
                Text(status.primary)
                    .font(Theme.Typography.rowEmphasized)
                    .foregroundStyle(Color.primary)
            }
            .fixedSize(horizontal: !stacksStatus, vertical: false)
            if let detail = status.detail {
                Text(detail)
                    .font(Theme.Typography.metadata)
                    .foregroundStyle(Theme.Palette.metadata)
                    .truncationMode(.tail)
            }
        }
        .monospacedDigit()
        .multilineTextAlignment(stacksStatus ? .leading : .trailing)
        .lineLimit(stacksStatus ? nil : 1)
        .frame(
            minWidth: stacksStatus ? nil : statusWidth,
            maxWidth: stacksStatus ? nil : statusMaxWidth,
            alignment: stacksStatus ? .leading : .trailing
        )
        // As wide as its lines, within those bounds: the teams take the
        // rest of the row.
        .fixedSize(horizontal: !stacksStatus, vertical: false)
    }
}

/// Every game on a league's board for the scope, as a sheet: what a rail's
/// "All 11" opens. One card of rows, live first, then to come, then
/// results, each opening its game's sheet over this one. Reads the model,
/// so the scores stay current while it's up.
struct HomeLeagueGamesSheet: View {
    let league: LeagueID
    let model: HomeViewModel

    @State private var selectedGame: HomeGameSelection?

    @Environment(\.horizontalSizeClass) private var sizeClass
    @Namespace private var rowZoom

    private var games: [HomeLeagueGame] {
        model.leagueBlocks.first { $0.league == league }?.games ?? []
    }

    var body: some View {
        NavigationStack {
            ScrollView(.vertical) {
                list(games)
                    .padding(Theme.Layout.screenMargin(sizeClass))
                    .readableContentWidth()
            }
            .themeAmbientPage()
            .navigationTitle(league.descriptor.displayName)
            .toolbarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    SheetCloseButton()
                        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                        .accessibilityIdentifier("home.leagues.list.close")
                }
                // The button draws its own glass circle.
                .sharedBackgroundVisibility(.hidden)
            }
            .sheet(item: $selectedGame) { selection in
                GameDetailView(game: selection.entry.game, team: selection.entry.team)
                    .teamLinksCloseSheet()
                    .zoomTransition(sourceID: selection.sourceID, in: rowZoom)
            }
        }
        // Full height: a league's day can run to a dozen games.
        .presentationDetents([.large])
    }

    /// The games under a label for each kind the league has, most pressing
    /// first, as the board's order already is: "Live", "Upcoming", "Final".
    private func list(_ games: [HomeLeagueGame]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(games.enumerated()), id: \.element.id) { index, entry in
                if index == 0 || games[index - 1].phase != entry.phase {
                    Text(Self.label(for: entry.phase))
                        .eyebrowStyle()
                        .foregroundStyle(Theme.Palette.metadata)
                        .frame(minHeight: Theme.Layout.Row.dense, alignment: .bottomLeading)
                        .accessibilityAddTraits(.isHeader)
                }
                row(entry, isLast: index == games.count - 1 || games[index + 1].phase != entry.phase)
            }
            if games.isEmpty {
                Text("No games to show.")
                    .font(Theme.Typography.summary)
                    .foregroundStyle(Theme.Palette.metadata)
                    .frame(maxWidth: .infinity, minHeight: Theme.Layout.Row.single, alignment: .leading)
            }
        }
        .padding(.horizontal, Theme.Layout.cardPadding)
        .padding(.vertical, Theme.Grid.x1)
        .contentCard()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("home.leagues.list.\(league.path)")
    }

    private static func label(for phase: HomeLeagueGame.Phase) -> String {
        switch phase {
        case .live: "Live"
        case .upcoming: "Upcoming"
        case .final: "Final"
        }
    }

    private func row(_ entry: HomeLeagueGame, isLast: Bool) -> some View {
        let sourceID = "leagues.all|\(entry.id)"
        return Button {
            selectedGame = HomeGameSelection(entry: model.sheetEntry(for: entry), sourceID: sourceID)
        } label: {
            HomeLeagueGameRow(entry: entry, now: model.now, showsDivider: !isLast)
        }
        .buttonStyle(.plain)
        .zoomSource(id: sourceID, in: rowZoom)
        .accessibilityLabel(entry.accessibilityLabel(now: model.now))
        .accessibilityHint("Opens the game.")
        .accessibilityIdentifier("home.leagues.list.game.\(entry.id)")
    }
}

// MARK: - Top performers

/// A favorite's top performer: the leader's headshot, found as a roster's
/// is, on a faint field of the team's colour with the team's crest in its
/// corner, then the figure, the stat and the name. A button that opens the
/// player's sheet on the favorite's page.
struct HomePerformerCard: View {
    let performer: HomePerformer
    /// The row's full width, at accessibility sizes.
    var fillsWidth = false
    let action: @MainActor () -> Void

    var body: some View {
        let team = performer.team
        let leader = performer.row.leader
        PerformerCard(
            figure: performer.row.value,
            label: performer.board.label,
            name: leader.shortName.isEmpty ? leader.name : leader.shortName,
            fillHex: TeamColors.fillHex(for: team),
            alternateHex: team.alternateColorHex.isEmpty ? nil : team.alternateColorHex,
            fillsWidth: fillsWidth,
            accessibilityLabel: performer.accessibilityLabel,
            identifier: "home.performers.\(team.id)",
            action: action
        ) { _ in
            AthleteHeadshot(
                // No headshot in the feed counts as ESPN's silhouette, as
                // on a roster, so the other sources are asked.
                photo: leader.headshotURL.isEmpty ? missingHeadshot : leader.headshotURL,
                espnID: leader.athleteID,
                league: team.league,
                name: leader.name,
                number: leader.jersey,
                team: team,
                showsProgress: false
            ) {
                Image("blank")
                    .resizable()
            }
            .aspectRatio(contentMode: .fill)
        } crest: { size in
            TeamLogo(team: team, size: size)
        }
        .accessibilityHint("Shows the player.")
    }
}

extension HomePerformer {
    /// "Chiefs: Patrick Mahomes, 1,234 passing yards".
    var accessibilityLabel: String {
        let name = row.leader.name.isEmpty ? row.leader.shortName : row.leader.name
        return "\(team.shortName): \(name), \(row.value) \(board.title)"
    }
}

/// A performer's card while the leaders load: its size, in placeholder.
struct HomePerformerCardPlaceholder: View {
    /// A neutral grey for the field behind the headshot.
    private static let fieldHex = "8E8E93"

    var body: some View {
        PerformerCard(
            figure: "00.0",
            label: "STAT",
            name: "Player",
            fillHex: Self.fieldHex
        ) { _ in
            LoadingViewCircle()
        } crest: { _ in
            EmptyView()
        }
        .redacted(reason: .placeholder)
        .placeholderPulse()
        .accessibilityHidden(true)
    }
}

// MARK: - Standings

/// A favorite's slice of its table, as a card of its own: the table's name
/// beside the team's crest, then its row and the rows either side — rank,
/// crest, name, record, and the points (soccer) or the streak — the
/// favorite's on one continuous band of its colour, as a team page's
/// standings pick it out.
struct HomeStandingsCard: View {
    let slice: HomeStandingsSlice

    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @ScaledMetric(relativeTo: .subheadline) private var titleCrestSize: CGFloat = Theme.Layout.Crest.s
    @ScaledMetric(relativeTo: .subheadline) private var crestSize: CGFloat = Theme.Layout.Crest.xs
    @ScaledMetric(relativeTo: .subheadline) private var rankWidth: CGFloat = 24
    @ScaledMetric(relativeTo: .subheadline) private var recordWidth: CGFloat = 56
    @ScaledMetric(relativeTo: .subheadline) private var lastWidth: CGFloat = 40

    private var fillsRow: Bool { dynamicTypeSize.isAccessibilitySize }

    /// The last column: a soccer table's points, else the streak where the
    /// feed keeps one; none for a poll.
    private enum LastColumn {
        case points
        case streak
    }

    private var lastColumn: LastColumn? {
        switch slice.kind {
        case .pointsTable: return .points
        case .rankings: return nil
        case .records: return slice.rows.contains { !$0.entry.streak.isEmpty } ? .streak : nil
        }
    }

    var body: some View {
        let column = lastColumn
        VStack(alignment: .leading, spacing: Theme.Grid.x1) {
            HStack(spacing: Theme.Grid.x1) {
                // On the card: the crest as the rows draw theirs, outlined
                // in Dark Mode only where it would sink into the card.
                TeamLogo(team: slice.team, size: titleCrestSize)
                Text(slice.title)
                    .font(Theme.Typography.groupLabel)
                    .foregroundStyle(Color.primary)
                    .lineLimit(fillsRow ? nil : 1)
            }
            .frame(minHeight: Theme.Layout.Row.dense)

            VStack(spacing: 0) {
                heading(column)
                ForEach(slice.rows) { row in
                    rowView(row, lastColumn: column)
                }
            }
        }
        .padding(Theme.Layout.cardPadding)
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .contentCard()
        .contentShape(Theme.Radius.cardShape)
    }

    /// The columns' headings, silent to VoiceOver: each row says its own.
    private func heading(_ lastColumn: LastColumn?) -> some View {
        HStack(spacing: Theme.Grid.x1) {
            Text("#")
                .frame(minWidth: rankWidth, alignment: .trailing)
            Text("Team")
                .frame(maxWidth: .infinity, alignment: .leading)
            Text(slice.kind == .pointsTable ? "W-D-L" : "Record")
                .frame(minWidth: recordWidth, alignment: .trailing)
            if let lastColumn {
                Text(lastColumn == .points ? "Pts" : "Strk")
                    .frame(minWidth: lastWidth, alignment: .trailing)
            }
        }
        .font(Theme.Typography.label)
        .foregroundStyle(Theme.Palette.metadata)
        .padding(.horizontal, Theme.Grid.x1)
        .frame(minHeight: Theme.Layout.Row.dense)
        .accessibilityHidden(true)
    }

    private func rowView(_ row: HomeStandingsSlice.Row, lastColumn: LastColumn?) -> some View {
        HStack(spacing: Theme.Grid.x1) {
            Text("\(row.rank)")
                .foregroundStyle(row.isFollowed ? Color.primary : Theme.Palette.metadata)
                .frame(minWidth: rankWidth, alignment: .trailing)
            HStack(spacing: Theme.Grid.half) {
                TeamLogo(team: crestTeam(for: row.entry), size: crestSize)
                Text(name(of: row.entry))
                    .lineLimit(1)
                if row.isFollowed {
                    FollowedMarker()
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            Text(record(of: row.entry))
                .monospacedDigit()
                .lineLimit(1)
                .frame(minWidth: recordWidth, alignment: .trailing)
            if let lastColumn {
                Text(value(of: row.entry, in: lastColumn))
                    .monospacedDigit()
                    .lineLimit(1)
                    .frame(minWidth: lastWidth, alignment: .trailing)
            }
        }
        .font(row.isFollowed ? Theme.Typography.rowEmphasized : Theme.Typography.row)
        .padding(.horizontal, Theme.Grid.x1)
        .frame(minHeight: Theme.Layout.Row.dense)
        // One band behind the whole row: a stack's background spans its
        // columns, where a grid's broke into one per cell.
        .background {
            if row.isFollowed {
                // The team's accent, so the band shows on a dark card too.
                Theme.Radius.smallShape
                    .fill(TeamColors.accent(for: slice.team).opacity(Theme.selectionWashOpacity(contrast: contrast)))
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spokenRow(row, lastColumn: lastColumn))
        .accessibilityAddTraits(row.isFollowed ? .isSelected : [])
    }

    private func name(of entry: StandingsEntry) -> String {
        entry.shortName.isEmpty ? entry.name : entry.shortName
    }

    /// The record without the points a soccer row's summary carries, which
    /// have their own column: `"5-0-0"`.
    private func record(of entry: StandingsEntry) -> String {
        let record = entry.record
        if slice.kind == .pointsTable {
            return "\(record.wins)-\(record.ties)-\(record.losses)"
        }
        return record.summary
    }

    private func value(of entry: StandingsEntry, in column: LastColumn) -> String {
        switch column {
        case .points: return entry.record.points.map(String.init) ?? ""
        case .streak: return entry.streak
        }
    }

    /// "1st, Chiefs, 4-0, streak W4".
    private func spokenRow(_ row: HomeStandingsSlice.Row, lastColumn: LastColumn?) -> String {
        var parts = [ordinalString(row.rank), name(of: row.entry), record(of: row.entry)]
        if let lastColumn {
            let value = value(of: row.entry, in: lastColumn)
            if !value.isEmpty {
                parts.append(lastColumn == .points ? "\(value) points" : "streak \(value)")
            }
        }
        return parts.joined(separator: ", ")
    }

    /// A stand-in `TeamRef` for drawing a row's crest through `TeamLogo`,
    /// which falls back to a monogram, as the team page's table does.
    private func crestTeam(for entry: StandingsEntry) -> TeamRef {
        TeamRef(
            league: slice.team.league, espnID: entry.teamID,
            displayName: entry.name, shortName: entry.shortName,
            abbreviation: entry.abbreviation, location: "",
            colorHex: "", alternateColorHex: "",
            logoURL: entry.logoURL, logoDarkURL: nil, logoAsset: nil
        )
    }
}

extension HomeStandingsSlice {
    /// "Chiefs standings, AFC West: 1st, Chiefs, 4-0; 2nd, Chargers, 3-1".
    var accessibilityLabel: String {
        let lines = rows.map { row -> String in
            let name = row.entry.shortName.isEmpty ? row.entry.name : row.entry.shortName
            return "\(ordinalString(row.rank)), \(name), \(row.entry.record.summary)"
        }
        return "\(team.shortName) standings, \(title): " + lines.joined(separator: "; ")
    }
}

/// A slice's placeholder while the standings load: its size, in skeleton
/// blocks.
struct HomeStandingsCardPlaceholder: View {
    @ScaledMetric(relativeTo: .subheadline) private var lineHeight: CGFloat = 16

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Grid.x2) {
            LoadingView()
                .frame(width: 128, height: lineHeight)
            ForEach(0..<4, id: \.self) { _ in
                LoadingView()
                    .frame(height: lineHeight)
            }
        }
        .padding(Theme.Layout.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentCard()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Loading"))
    }
}
