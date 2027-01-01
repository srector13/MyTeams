//
//  LeadersViews.swift
//  myTeams
//
//  Created by Stephen Rector on 9/28/26.
//  Copyright © 2026 Stephen Rector. All rights reserved.
//

import SwiftUI

/// The team page's leaders: the team's best player on each of its sport's
/// boards, as a rail of cards on the page, and the link into the whole
/// league's (`LeagueLeadersView`).
///
/// Reads the leaders from `TeamModel`, which loads them with the rest of
/// the page and keeps them, so a page coming back does not refetch them.
struct LeadersSection<Player: RosterPlayer>: View {
    let model: TeamModel<Player>
    let team: TeamRef

    @State private var showingLeague = false

    /// A leader tapped on the league's boards, whose team's page opens
    /// once the boards' sheet is down (t_8d15e070).
    @State private var pickedLeader: StatLeader?

    /// Opens a leader's team page and their sheet on it; absent in
    /// previews.
    @Environment(TeamNavigator.self) private var navigator: TeamNavigator?

    /// The season the leaders are for, `"2025-26 regular season"`, once
    /// it's known (`StatLeaders.cardCaption`, T6).
    @State private var seasonCaption = ""

    /// The team's accent for the league sheet's rows: its colour, or a
    /// lighter or darker one where that wouldn't stand out on the card, in
    /// light mode or dark (F3, T9).
    private var teamAccent: Color { TeamColors.accent(for: team) }

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// How far the rail reaches past its column (`teamPageRailMargin`).
    @Environment(\.teamPageRailMargin) private var railMargin

    /// The team's leaders, one card per board that has one.
    private var leaderCards: [TeamLeader] {
        model.leaders.compactMap { board in
            board.rows.first.map { TeamLeader(board: board, row: $0) }
        }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Layout.headerToContent) {
            PageSectionHeader("Leaders") {
                // The one way to more (F6), named for where it goes: the
                // whole league's boards, "NFL ›".
                HeaderLink(team.league.badge, identifier: "leaders.league") {
                    showingLeague = true
                }
                .accessibilityLabel("\(team.league.badge) Leaders")
            }

            leadersContent

            // The season the figures are for (T6), once it's known: under
            // the cards, clear of the page's tint at its top, where small
            // grey text doesn't read.
            if !seasonCaption.isEmpty, !model.leaders.isEmpty {
                Text(seasonCaption)
                    .font(Theme.Typography.metadata)
                    .foregroundStyle(Theme.Palette.metadata)
                    .accessibilityIdentifier("leaders.season")
            }
        }
        // A leader picked on the boards opens once the sheet is down, so
        // their player sheet never races this one's dismissal.
        .sheet(isPresented: $showingLeague, onDismiss: { openPickedLeader() }) {
            LeagueLeadersView(
                league: team.league,
                followedTeamID: team.espnID,
                teamColor: teamAccent,
                onPick: { pickedLeader = $0 }
            )
        }
        // The season's name, which the page's model doesn't keep: the
        // team's leaders document it just loaded, from the feed cache it
        // was stored in, so no second request in the usual case. Again
        // whenever the boards change.
        .task(id: model.leaders) {
            guard !model.leaders.isEmpty else { return }
            let team = team
            let (result, _) = await HTTPClient.withFeedCache(.preferCache(maxAge: StatLeaders.captionCacheAge)) {
                await downloadStatLeaders(league: team.league, teamID: team.espnID, depth: 1)
            }
            if case .success(let leaders) = result {
                seasonCaption = leaders.cardCaption
            }
        }
    }

    /// The leaders' cards, or what stands in for them while they load,
    /// when the feed has none, or when it could not be reached.
    @ViewBuilder
    private var leadersContent: some View {
        if model.leaders.isEmpty {
            switch model.leadersState {
            case .loading:
                // Skeleton cards, as the other sections load (X-6).
                loadingRail
            case .loaded:
                SectionStatusView(message: "No team leaders yet")
                    .contentCard()
            case .failed:
                SectionStatusView(message: "Couldn't load the team leaders") {
                    Task { await model.reloadLeaders() }
                }
                .contentCard()
            }
        } else if dynamicTypeSize.isAccessibilitySize && !Diag.on("rails") {
            // At accessibility text sizes the rail becomes a list.
            StackedCarousel(items: leaderCards, isInset: false) { leader in
                leaderButton(leader)
            }
        } else {
            PerformerRail(margin: railMargin) {
                ForEach(leaderCards) { leader in
                    leaderButton(leader)
                }
            }
        }
    }

    /// Placeholder cards in the rail's place while the leaders load, laid
    /// out as it is so the section keeps its height. Still: nothing to
    /// scroll to.
    private var loadingRail: some View {
        PerformerRail(margin: railMargin) {
            ForEach(0..<5, id: \.self) { _ in
                LoadingLeaderCard(surface: Theme.Surface.contentCard)
            }
        }
        .scrollDisabled(true)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Loading"))
    }

    /// A team leader's card, which opens their player sheet on this page
    /// (`TeamNavigator`).
    @ViewBuilder
    private func leaderButton(_ leader: TeamLeader) -> some View {
        let card = TeamLeaderCard(
            board: leader.board,
            row: leader.row,
            teamColor: teamAccent,
            team: team,
            surface: Theme.Surface.contentCard
        )
        if let navigator, !leader.row.leader.athleteID.isEmpty {
            Button {
                navigator.open(team, playerID: leader.row.leader.athleteID)
            } label: {
                card.contentShape(Theme.Radius.innerShape)
            }
            .buttonStyle(.plain)
            .accessibilityHint("Shows the player.")
            .accessibilityIdentifier("leaders.card.\(leader.row.leader.athleteID)")
        } else {
            card
        }
    }

    /// Opens the team page of the leader picked on the league's boards,
    /// with their player sheet on it: this page for one of this team's
    /// players, a favorite's tab, or the team's page pushed over this one.
    private func openPickedLeader() {
        guard let leader = pickedLeader, let navigator else { return }
        pickedLeader = nil
        if leader.teamID == team.espnID {
            navigator.open(team, playerID: leader.athleteID)
        } else {
            navigator.open(
                teamID: TeamRef.id(league: team.league, espnID: leader.teamID),
                playerID: leader.athleteID
            )
        }
    }
}

/// A board and its top row, as the team page shows them.
private struct TeamLeader: Identifiable {
    let board: LeaderBoard
    let row: LeaderBoardRow

    var id: LeaderBoard.ID { board.id }
}

/// One board's leader as a card (`PerformerCard`): the player's headshot
/// on a faint field of the team's colour with its crest in the corner,
/// then the figure, the stat's label and the player.
///
/// A fixed-width card on a rail, scaled with the text; a full-width row
/// in the accessibility-size list.
struct TeamLeaderCard: View {
    let board: LeaderBoard
    let row: LeaderBoardRow
    /// The team's accent, as the callers work it out. The card's own bar
    /// is drawn from the team's colours, which keeps it visible on the
    /// card in either appearance.
    let teamColor: Color
    /// The leader's team, whose league and club the headshot's other
    /// sources look the player up by (`AthleteHeadshot`), and whose colour
    /// and crest the card takes.
    let team: TeamRef
    /// The card's fill: the inset surface inside another card (the
    /// default), the card surface on the page.
    var surface: Color = Theme.Surface.insetCard

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let leader: StatLeader = row.leader
        PerformerCard(
            figure: row.value,
            label: board.label,
            name: leader.shortName.isEmpty ? leader.name : leader.shortName,
            fillHex: TeamColors.fillHex(for: team),
            alternateHex: team.alternateColorHex,
            fillsWidth: dynamicTypeSize.isAccessibilitySize,
            surface: surface,
            accessibilityLabel: "\(leader.name), \(row.value) \(board.label)",
            action: nil
        ) { size in
            LeaderHeadshot(leader: leader, league: team.league, team: team, size: size)
        } crest: { size in
            TeamLogo(team: team, size: size)
        }
    }
}

/// A `TeamLeaderCard`'s placeholder while the leaders load: its headshot,
/// figure, label and name as skeleton blocks, at its size (X-6).
struct LoadingLeaderCard: View {
    /// As the card's fill (`TeamLeaderCard.surface`).
    var surface: Color = Theme.Surface.insetCard

    @ScaledMetric(relativeTo: .footnote) private var cardWidth: CGFloat = 128
    @ScaledMetric(relativeTo: .footnote) private var cardHeight: CGFloat = 176
    @ScaledMetric(relativeTo: .footnote) private var headshotSize: CGFloat = 72

    var body: some View {
        VStack(spacing: Theme.Grid.x1) {
            LoadingViewCircle()
                .frame(width: headshotSize, height: headshotSize)
            LoadingView()
                .frame(width: 48, height: 24)
            LoadingView()
                .frame(width: 64, height: 12)
            LoadingView()
                .frame(width: 80, height: 12)
        }
        .frame(width: cardWidth, height: cardHeight)
        .background(surface, in: Theme.Radius.innerShape)
    }
}

/// The team colour beside a figure or title drawn in label ink: a thin
/// capsule as tall as the text, for the player sheet's section titles
/// (B-3). Put it in an `HStack` sized to its text
/// (`fixedSize(horizontal: false, vertical: true)`). Decorative, so
/// VoiceOver skips it.
struct TeamAccentBar: View {
    let color: Color

    var body: some View {
        Capsule()
            .fill(color)
            .frame(width: Theme.Grid.half)
            .accessibilityHidden(true)
    }
}

/// A leader's headshot in a circle, found as a roster player's is
/// (`AthleteHeadshot`): ESPN's, else for soccer FotMob, API-Football and
/// TheSportsDB, then Wikimedia Commons; a grey silhouette where none has
/// one. Long-press a fallback photo for its credit.
private struct LeaderHeadshot: View {
    let leader: StatLeader
    let league: LeagueID
    /// The leader's club, for the soccer sources that look a player up by
    /// club; `nil` skips them.
    let team: TeamRef?
    let size: CGFloat

    var body: some View {
        AthleteHeadshot(
            // No headshot in the feed counts as ESPN's silhouette, as on a
            // roster (`headshotURL`), so the other sources are asked.
            photo: leader.headshotURL.isEmpty ? missingHeadshot : leader.headshotURL,
            espnID: leader.athleteID,
            league: league,
            name: leader.name,
            number: leader.jersey,
            team: team,
            showsProgress: false
        ) {
            Image("blank")
                .resizable()
        }
        .aspectRatio(contentMode: .fill)
        .frame(width: size, height: size)
        .clipShape(Circle())
    }
}

/// A league's leaderboards, as a sheet: each of its sport's boards, ten
/// deep, a heading on the page over its card of rows, with the followed
/// team's players picked out in its colour.
struct LeagueLeadersView: View {
    let league: LeagueID
    /// The ESPN id of the team whose players are highlighted, if any.
    var followedTeamID: String?
    /// The highlight; the brand theme's accent without one.
    var teamColor: Color?
    /// Given, a row is a button that hands its leader here and closes the
    /// sheet, so the presenter can open their team's page (t_8d15e070).
    var onPick: ((StatLeader) -> Void)? = nil

    @Environment(\.dismiss) private var dismiss
    @Environment(\.brandTheme) private var brandTheme
    @Environment(\.horizontalSizeClass) private var sizeClass

    @State private var leaders: StatLeaders?
    @State private var state: SectionLoadState = .loading

    private var boards: [LeaderBoard] {
        leaders.map { leaderBoards(from: $0, kind: league.descriptor.kind, depth: 10) } ?? []
    }

    var body: some View {
        NavigationStack {
            content
                .background(Theme.Surface.content)
                .navigationTitle("\(league.descriptor.displayName) Leaders")
                // The season under the title, rather than in a bare first
                // row of the list (LL-3).
                .navigationSubtitle(subtitle)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        // Read-only: nothing to confirm, so it closes, the
                        // one way every sheet does (T6, X-8).
                        TeamSheetCloseButton(identifier: "leagueLeaders.close")
                    }
                }
        }
        // Full height: ten-deep boards are a long list (X-9).
        .presentationDetents([.large])
        // A page-sized sheet on iPad, not the small form sheet.
        .presentationSizing(.page)
        .task(id: league) { await load() }
    }

    @ViewBuilder
    private var content: some View {
        let shown = boards
        if shown.isEmpty {
            switch state {
            case .loading:
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .loaded:
                SectionStatusView(message: "No leaders yet this season")
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            case .failed:
                SectionStatusView(message: "Couldn't load the leaders") {
                    Task { await load() }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        } else {
            ScrollView(.vertical) {
                // Lazy by board: eighty rows, each with a headshot to find.
                LazyVStack(alignment: .leading, spacing: Theme.Layout.sectionGap) {
                    ForEach(shown) { board in
                        boardSection(board)
                    }
                }
                .padding(Theme.Layout.screenMargin(sizeClass))
                // A readable column on an iPad's page-sized sheet.
                .readableContentWidth(600)
            }
        }
    }

    /// One board: its title on the page, its rows in a card.
    private func boardSection(_ board: LeaderBoard) -> some View {
        VStack(alignment: .leading, spacing: Theme.Layout.headerToContent) {
            PageSectionHeader(board.title)

            VStack(spacing: 0) {
                ForEach(Array(board.rows.enumerated()), id: \.element.id) { index, row in
                    leaderRow(row, label: board.label, isLast: index == board.rows.count - 1)
                }
            }
            .padding(.horizontal, Theme.Layout.cardPadding)
            .padding(.vertical, Theme.Grid.x1)
            .contentCard()
        }
    }

    /// A board's row: a button to the leader's team page and their player
    /// sheet on it (`onPick`), for a leader the feed gave a team.
    private func leaderRow(_ row: LeaderBoardRow, label: String, isLast: Bool) -> some View {
        let followed = row.leader.teamID == followedTeamID
        let content = LeaderRow(row: row, label: label, followed: followed, league: league)
            .modifier(LeaderRowBackground(
                followed: followed,
                teamColor: teamColor ?? brandTheme.accentColor,
                showsDivider: !isLast
            ))
        return Group {
            if let onPick, Self.canPick(row.leader) {
                Button {
                    onPick(row.leader)
                    dismiss()
                } label: {
                    content.contentShape(.rect)
                }
                // Label ink, not the tint: it reads as the row it was.
                .buttonStyle(.plain)
                .accessibilityHint("Opens the player on their team's page.")
                .accessibilityIdentifier("leagueLeaders.row.\(row.leader.athleteID)")
            } else {
                content
            }
        }
    }

    /// Whether a leader names both themself and their team, which opening
    /// their team's page and player sheet needs.
    static func canPick(_ leader: StatLeader) -> Bool {
        !leader.athleteID.isEmpty && !leader.teamID.isEmpty
    }

    /// The season caption, once the leaders have loaded; empty until then,
    /// which shows no subtitle.
    private var subtitle: String {
        guard let leaders, !leaders.seasonName.isEmpty else { return "" }
        return Self.caption(leaders)
    }

    /// "2025-26 · Regular Season". A soccer feed names its season type
    /// after the season ("2026-27 English Premier League" twice), so a
    /// repeat is dropped.
    static func caption(_ leaders: StatLeaders) -> String {
        var parts = [leaders.seasonName]
        if leaders.seasonType != leaders.seasonName { parts.append(leaders.seasonType) }
        return parts.filter { !$0.isEmpty }.joined(separator: " · ")
    }

    private func load() async {
        if state == .failed { state = .loading }
        switch await downloadStatLeaders(league: league, depth: 10) {
        case .success(let loaded):
            leaders = loaded
            state = .loaded
        case .failure(.cancelled):
            break
        case .failure:
            if leaders == nil { state = .failed }
        }
    }
}

/// One row of a league leaderboard. Its background is the row's
/// (`LeaderRowBackground`).
private struct LeaderRow: View {
    let row: LeaderBoardRow
    let label: String
    let followed: Bool
    /// The board's league, for the headshot's other sources.
    let league: LeagueID

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// The rank column, wide enough for "10" at the current text size.
    @ScaledMetric(relativeTo: .subheadline) private var rankWidth: CGFloat = 24

    /// The headshot, which scales with the player's name beside it (B-3).
    @ScaledMetric(relativeTo: .body) private var headshotSize: CGFloat = Theme.Layout.Headshot.row

    /// At accessibility text sizes the figure moves under the player, so
    /// the name keeps the row's width.
    private var stacksFigure: Bool { dynamicTypeSize.isAccessibilitySize }

    var body: some View {
        let layout = stacksFigure
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Theme.Grid.x1))
            : AnyLayout(HStackLayout(spacing: Theme.Grid.x1))

        layout {
            HStack(spacing: Theme.Grid.x1) {
                Text("\(row.rank)")
                    .font(Theme.Typography.row)
                    .monospacedDigit()
                    .foregroundStyle(Theme.Palette.metadata)
                    .frame(width: rankWidth, alignment: .trailing)

                // A league's leaders play for every club: each is looked up
                // by the club the feed names beside them.
                LeaderHeadshot(leader: row.leader, league: league, team: row.leader.club(in: league), size: headshotSize)

                player
            }

            if !stacksFigure {
                Spacer(minLength: 0)
            }

            VStack(alignment: stacksFigure ? .leading : .trailing, spacing: 0) {
                Text(row.value)
                    .font(Theme.Typography.rowFigure)
                Text(label)
                    .font(Theme.Typography.label)
                    .foregroundStyle(Theme.Palette.metadata)
            }
        }
        // One VoiceOver element per row, which says when it's the
        // followed team's player rather than leaving that to bold type and
        // a wash (LL-2).
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(followed ? .isSelected : [])
    }

    /// The player's name over their club and position, and the feed's
    /// stat line where it says more than the figure.
    private var player: some View {
        VStack(alignment: .leading, spacing: Theme.Grid.textPair) {
            HStack(spacing: Theme.Grid.half) {
                Text(row.leader.name)
                    .font(followed ? Theme.Typography.action : Theme.Typography.body)
                    .lineLimit(stacksFigure ? nil : 1)

                if followed {
                    FollowedMarker()
                }
            }

            Text([row.leader.teamAbbreviation, row.leader.position].filter { !$0.isEmpty }.joined(separator: " · "))
                .font(Theme.Typography.metadata)
                .foregroundStyle(Theme.Palette.metadata)

            if let detail = row.detail {
                Text(detail)
                    .font(Theme.Typography.metadata)
                    .foregroundStyle(Theme.Palette.metadata)
                    .lineLimit(stacksFigure ? nil : 2)
            }
        }
    }
}

/// A leaderboard row in its card: at least a two-line row tall, a hairline
/// under it unless it is the board's last, and the followed team's players
/// picked out in a wash of its accent (T6; `TeamColors.accent(for:)` from
/// the team page, so it shows in dark mode too, F3) that runs a little
/// past the row's text either side.
private struct LeaderRowBackground: ViewModifier {
    let followed: Bool
    let teamColor: Color
    let showsDivider: Bool

    @Environment(\.colorSchemeContrast) private var contrast

    func body(content: Content) -> some View {
        content
            .padding(.vertical, Theme.Grid.x1)
            .frame(maxWidth: .infinity, minHeight: Theme.Layout.Row.double, alignment: .leading)
            .background {
                if followed {
                    Theme.Radius.badgeShape
                        .fill(teamColor.opacity(Theme.selectionWashOpacity(contrast: contrast)))
                        .padding(.horizontal, -Theme.Grid.x1)
                        .accessibilityHidden(true)
                }
            }
            .overlay(alignment: .bottom) {
                if showsDivider {
                    Divider()
                }
            }
    }
}

#Preview {
    LeagueLeadersView(league: .nhl)
}
