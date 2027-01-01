//
//  HomeSections.swift
//  myTeams
//
//  Created by Stephen Rector on 1/27/20.
//  Copyright © 2020 Stephen Rector. All rights reserved.
//

import SwiftUI

/// A section's heading in its earlier call shape, for the code that still
/// names one: drawn as `PageSectionHeader` draws it, the title in primary
/// ink with whatever controls or links belong on the right. The symbol is
/// no longer drawn.
struct SectionHeader<Accessory: View>: View {
    let systemImage: String
    let title: String
    @ViewBuilder var accessory: Accessory

    var body: some View {
        PageSectionHeader(title) {
            accessory
        }
    }
}

extension SectionHeader where Accessory == EmptyView {
    init(systemImage: String, title: String) {
        self.init(systemImage: systemImage, title: title) { EmptyView() }
    }
}

/// Marks the followed team's row (a standings row, a leaderboard row) by
/// shape, so it doesn't rest on bold type and a faint team-colour wash
/// alone (T-7, LL-2). Silent to VoiceOver: the row carries the
/// `isSelected` trait instead.
struct FollowedMarker: View {
    var body: some View {
        Image(systemName: "star.fill")
            .symbolRenderingMode(.hierarchical)
            .foregroundStyle(.primary)
            .imageScale(.small)
            .accessibilityHidden(true)
    }
}

/// A menu in a section header that filters or sorts the section in place:
/// its symbol in the link colour on a small opaque circle, 32 pt across in
/// a 44 pt touch target, as `HeaderControlLabel` draws a worded one. Not
/// glass: it is a control in the page, and glass is for chrome.
struct SectionHeaderMenu<Content: View>: View {
    /// What the menu does, for VoiceOver ("Sort roster").
    let title: String
    let systemImage: String
    let identifier: String
    @ViewBuilder var content: Content

    /// The circle as drawn, which grows with the header's text.
    @ScaledMetric(relativeTo: .subheadline) private var diameter: CGFloat = Theme.Layout.Control.pill

    var body: some View {
        Menu {
            content
        } label: {
            Image(systemName: systemImage)
                .font(Theme.Typography.headerLink)
                .foregroundStyle(Theme.Palette.link)
                .frame(width: diameter, height: diameter)
                .background(Theme.Surface.contentCard, in: Circle())
                .frame(minWidth: Theme.Layout.minimumHitTarget, minHeight: Theme.Layout.minimumHitTarget)
                .contentShape(.rect)
        }
        .menuIndicator(.hidden)
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityIdentifier(identifier)
    }
}

/// Stands in for a section's content when it has none to show: either the
/// feed answered with nothing, or it could not be reached and `retry` is
/// offered. The one pattern every section's empty and failed states take:
/// the message as a headline, a line of `detail` where there is more to
/// say, and the retry beneath.
struct SectionStatusView: View {
    let message: String
    /// A quieter line under the message.
    var detail: String? = nil
    var retry: (() -> Void)? = nil

    var body: some View {
        VStack(spacing: Theme.Grid.x1) {
            Text(message)
                .font(Theme.Typography.headline)
                .foregroundStyle(Color.primary)
                .multilineTextAlignment(.center)

            if let detail {
                Text(detail)
                    .font(Theme.Typography.metadata)
                    .foregroundStyle(Theme.Palette.metadata)
                    .multilineTextAlignment(.center)
            }

            if let retry {
                Button("Retry", action: retry)
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(Theme.Layout.cardPadding)
    }
}

/// A carousel's cards as a vertical list, for accessibility text sizes,
/// where a horizontal strip of cards can't hold the text (§5.3). Shows
/// `collapsedCount` items from `start` until the reader asks for the rest,
/// so a long schedule or roster doesn't bury the sections beneath it.
struct StackedCarousel<Item: Identifiable, Row: View>: View {
    let items: [Item]
    /// The first item shown while collapsed, such as the last result.
    var start = 0
    var collapsedCount = 5
    /// Whether the list keeps a card's padding at its sides and foot, as it
    /// does edge to edge inside one; `false` where what holds it already
    /// has its own.
    var isInset = true
    @ViewBuilder let row: (Item) -> Row

    @State private var showsAll = false

    private var shown: ArraySlice<Item> {
        if showsAll || items.count <= collapsedCount {
            return items[...]
        }
        let first = min(max(start, 0), items.count - collapsedCount)
        return items[first..<(first + collapsedCount)]
    }

    var body: some View {
        LazyVStack(alignment: .leading, spacing: Theme.Layout.groupGap) {
            ForEach(shown) { item in
                row(item)
            }

            if items.count > collapsedCount {
                HeaderLink(showsAll ? "Show Fewer" : "Show All \(items.count)", showsChevron: false) {
                    showsAll.toggle()
                }
            }
        }
        .padding(.horizontal, isInset ? Theme.Layout.cardPadding : 0)
        .padding(.bottom, isInset ? Theme.Layout.cardPadding : 0)
    }
}

/// The system's close button in a sheet's toolbar: the one way every
/// sheet with a navigation bar closes. Dismisses the sheet it is in.
struct TeamSheetCloseButton: View {
    let identifier: String

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        Button(role: .close) {
            dismiss()
        } label: {
            Label("Close", systemImage: "xmark")
        }
        // The toolbar's own icon-only label, not a row's.
        .labelStyle(.iconOnly)
        .accessibilityIdentifier(identifier)
    }
}

extension EnvironmentValues {
    /// How far a team page's rails reach past their column to run off the
    /// screen's edge: the page's side margin, which they keep as their
    /// scroll content's own, or nothing where a rail stands in one of two
    /// columns and has a neighbour beside it.
    @Entry var teamPageRailMargin: CGFloat = Theme.Layout.compactScreenMargin
}

extension View {
    /// Lets a table scroll sideways at accessibility text sizes, where it's
    /// wider than the screen, rather than squeezing its cells (§5.3).
    func scrollsSidewaysAtAccessibilitySizes() -> some View {
        modifier(ScrollsSidewaysAtAccessibilitySizes())
    }
}

private struct ScrollsSidewaysAtAccessibilitySizes: ViewModifier {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @ViewBuilder
    func body(content: Content) -> some View {
        if dynamicTypeSize.isAccessibilitySize {
            ScrollView(.horizontal) {
                content
            }
        } else {
            content
        }
    }
}

/// The roster: a rail of headshots with names, under a header whose two
/// menus filter and sort it.
///
/// `card` draws one player; `detail` is the sheet a tap opens. `filterMenu`
/// is supplied per sport, since the positions worth filtering by differ.
struct RosterSection<Player: RosterPlayer, Card: View, Detail: View, FilterMenu: View>: View {
    let model: TeamModel<Player>
    @ViewBuilder let card: (Player) -> Card
    @ViewBuilder let detail: (Player) -> Detail
    @ViewBuilder let filterMenu: FilterMenu

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @State private var selectedPlayer: Player?

    /// The rail's width, measured, from which each card's is worked out
    /// (`RosterPeek`); 0 until it's laid out.
    @State private var carouselWidth: CGFloat = 0

    /// The narrowest a card gets: its headshot's width, which scales with
    /// the name beneath (`PlayerCard`).
    @ScaledMetric(relativeTo: .footnote) private var minimumCardWidth: CGFloat = Theme.Layout.Headshot.card

    /// Where a player's sheet zooms from: their card (X-13).
    @Namespace private var cardZoom

    /// At accessibility text sizes the rail becomes a vertical list.
    private var usesStackedLayout: Bool { dynamicTypeSize.isAccessibilitySize }

    /// Each card's width, so the row shows whole cards and half of the
    /// next (T3); `nil` until the rail has been measured.
    private var cardWidth: CGFloat? {
        guard carouselWidth > 0 else { return nil }
        return RosterPeek.cardWidth(
            visibleWidth: carouselWidth - Theme.Layout.cardPadding,
            spacing: Theme.Layout.groupGap,
            minimum: minimumCardWidth
        )
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Layout.headerToContent) {
            PageSectionHeader("Roster") {
                HStack(spacing: 0) {
                    SectionHeaderMenu(
                        title: "Filter roster",
                        systemImage: "line.3.horizontal.decrease",
                        identifier: "roster.filter"
                    ) {
                        filterMenu
                    }

                    SectionHeaderMenu(
                        title: "Sort roster",
                        systemImage: "arrow.up.arrow.down",
                        identifier: "roster.sort"
                    ) {
                        Button("Name") { model.sort(by: .name) }
                        Button("Number") { model.sort(by: .number) }
                        Button("Position") { model.sort(by: .position) }
                    }
                }
            }

            rosterContent
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentCard()
        }
        .sheet(item: $selectedPlayer) { player in
            detail(player)
                .zoomTransition(sourceID: player.id, in: cardZoom)
        }
    }

    /// The players, or what stands in for them: the feed listed nobody (or
    /// the filter matches nobody), or it could not be reached.
    @ViewBuilder
    private var rosterContent: some View {
        if model.players.isEmpty, model.rosterState == .loaded {
            SectionStatusView(message: "No players to show")
        } else if model.players.isEmpty, model.rosterState == .failed {
            SectionStatusView(message: "Couldn't load the roster") {
                Task { await model.reloadRoster() }
            }
        } else if usesStackedLayout, !model.players.isEmpty {
            StackedCarousel(items: model.players, isInset: false) { player in
                playerButton(player) {
                    card(player)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .contentShape(.rect)
                }
            }
            .padding(Theme.Layout.cardPadding)
        } else {
            rosterCarousel
                .padding(.vertical, Theme.Layout.cardPadding)
        }
    }

    private var rosterCarousel: some View {
        ScrollView(.horizontal) {
            // Lazy so off-screen cards are never realized — and so an
            // unrealized card can never start work of its own.
            LazyHStack(alignment: .top, spacing: Theme.Layout.groupGap) {
                if model.players.isEmpty {
                    // Five placeholder cards, so the rail occupies its
                    // final height while the roster loads.
                    ForEach(0..<5, id: \.self) { _ in
                        LoadingPlayerView()
                            .frame(width: cardWidth)
                    }
                } else {
                    ForEach(model.players) { player in
                        playerButton(player) {
                            card(player)
                                .frame(width: cardWidth)
                                .environment(\.rosterCardWidth, cardWidth)
                        }
                    }
                }
            }
            .scrollTargetLayout()
        }
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.width
        } action: { width in
            carouselWidth = width
        }
        // The margins inset the first and last cards in line with the
        // card's padding, and the cards still scroll out to its edges.
        .contentMargins(.horizontal, Theme.Layout.cardPadding, for: .scrollContent)
        // A flick comes to rest on a card's leading edge, not mid-card (T-8).
        .scrollTargetBehavior(.viewAligned)
        .scrollIndicators(.hidden)
    }

    /// A player's card as a button that opens their sheet (T-3), so it has a
    /// pressed state, focus, and VoiceOver's button trait. No glass: it's
    /// content in a scrolling rail (§5.2).
    private func playerButton<CardLabel: View>(_ player: Player, @ViewBuilder label: () -> CardLabel) -> some View {
        Button {
            selectedPlayer = player
        } label: {
            label()
        }
        .buttonStyle(.plain)
        .zoomSource(id: player.id, in: cardZoom)
        .accessibilityLabel(accessibilityLabel(for: player))
        .accessibilityIdentifier("roster.player.\(player.id)")
    }

    /// "Jane Doe, number 23, Guard", skipping whatever the feed left blank.
    private func accessibilityLabel(for player: Player) -> String {
        [
            player.name,
            player.number.isEmpty ? "" : "number \(player.number)",
            player.position,
        ]
        .filter { !$0.isEmpty }
        .joined(separator: ", ")
    }
}

extension EnvironmentValues {
    /// The width a roster carousel gives each card (`RosterPeek`), which a
    /// card's caption wraps to (`PlayerCard`); `nil` outside the carousel.
    @Entry var rosterCardWidth: CGFloat? = nil
}

/// How wide a roster carousel's cards are, so the row shows a run of whole
/// cards and half of the next, and reads as one that scrolls (T3, F7):
/// four and a half on an iPhone, more on an iPad.
enum RosterPeek {
    /// The card width that fits the most whole cards, each at least
    /// `minimum` wide, and half a card into `visibleWidth`, with `spacing`
    /// after each card: `n` cards, `n` gaps and half a card fill it.
    static func cardWidth(visibleWidth: CGFloat, spacing: CGFloat, minimum: CGFloat) -> CGFloat {
        guard visibleWidth > 0, minimum > 0 else { return max(minimum, 0) }
        let fits = ((visibleWidth - minimum / 2) / (minimum + spacing)).rounded(.down)
        let whole = max(fits, 1)
        return max(minimum, (visibleWidth - whole * spacing) / (whole + 0.5))
    }
}

/// The schedule: a rail of game cards on the page, opened scrolled to the
/// next game still to be played.
///
/// `card` draws one game; `detail` is the sheet a tap opens. The header's
/// "See All" opens the whole schedule as a dated list (`FullScheduleSheet`,
/// F6), where the remaining games can go on the calendar. A season played
/// out says so with the record, rather than a rail of old results (T8).
struct ScheduleSection<Player: RosterPlayer, Card: View, Detail: View>: View {
    let model: TeamModel<Player>

    @ViewBuilder let card: (Game) -> Card
    @ViewBuilder let detail: (Game) -> Detail

    @State private var selectedGame: Game?

    /// The card at the rail's leading edge: the last result when the
    /// schedule lands, then wherever the reader scrolls.
    @State private var openingGame: Game.ID?

    /// The game whose new-event sheet is up, from its card's menu (R-7).
    @State private var calendarDraft: EventDraft?

    /// The whole schedule's sheet, from the header's "See All" (F6).
    @State private var showsFullSchedule = false

    /// Where a game's sheet zooms from: its card (X-13).
    @Namespace private var cardZoom

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// How far the rail reaches past its column (`teamPageRailMargin`).
    @Environment(\.teamPageRailMargin) private var railMargin

    /// Opens the opponent's page (t_8d15e070); absent in previews.
    @Environment(TeamNavigator.self) private var navigator: TeamNavigator?

    /// At accessibility text sizes the rail becomes a vertical list.
    private var usesStackedLayout: Bool { dynamicTypeSize.isAccessibilitySize }

    /// The season's record for a season played out: the schedule's, as
    /// the header counts it, or the standings row's for a schedule that is
    /// already empty (`TeamHeaderSummary.standingsRecord`).
    private var completedRecord: String? {
        if !model.games.isEmpty { return model.displayRecord().summary }
        return model.standings.flatMap { TeamHeaderSummary.standingsRecord(of: model.team.espnID, in: $0) }
    }

    /// Whether the season is over (T8): see `TeamHeaderSummary.seasonComplete`.
    private var seasonComplete: Bool {
        TeamHeaderSummary.seasonComplete(
            games: model.games,
            nextGame: model.nextGame,
            standingsRecord: completedRecord,
            scheduleLoaded: model.scheduleState == .loaded,
            now: Date()
        )
    }

    var body: some View {
        let complete = seasonComplete
        VStack(alignment: .leading, spacing: Theme.Layout.headerToContent) {
            PageSectionHeader("Schedule") {
                // The one way to more (F6): the whole schedule as a list.
                if !model.games.isEmpty {
                    HeaderLink("See All", identifier: "schedule.seeAll") {
                        showsFullSchedule = true
                    }
                }
            }

            scheduleContent(complete: complete)
        }
        .sheet(item: $selectedGame) { game in
            detail(game)
                .zoomTransition(sourceID: game.id, in: cardZoom)
        }
        .sheet(item: $calendarDraft) { draft in
            EventEditSheet(draft: draft) { calendarDraft = nil }
                .ignoresSafeArea()
        }
        .sheet(isPresented: $showsFullSchedule) {
            FullScheduleSheet(
                team: model.team,
                games: model.games,
                liveScores: model.liveScores,
                openingIndex: max(model.nextGame - (complete ? 0 : 1), 0),
                detail: detail
            )
            .teamLinksCloseSheet()
        }
    }

    @ViewBuilder
    private func scheduleContent(complete: Bool) -> some View {
        if complete {
            seasonCompletePanel
        } else if model.games.isEmpty && model.scheduleState != .loading {
            // A line, not a rail's height of empty card: a team between
            // seasons has nothing scheduled for months.
            scheduleStatus
        } else if usesStackedLayout && !model.games.isEmpty {
            // Opens on the last result, as the rail does.
            StackedCarousel(items: model.games, start: model.nextGame - 1, isInset: false) { game in
                gameButton(game)
            }
        } else {
            scheduleCarousel
        }
    }

    /// A season played out (T8): its record, where next season's games
    /// will appear, and the way to the season just played, in place of a
    /// rail of old results or "Nothing scheduled".
    private var seasonCompletePanel: some View {
        VStack(alignment: .leading, spacing: Theme.Grid.half) {
            Text(completedRecord.map { "Season complete · \($0)" } ?? "Season complete")
                .font(Theme.Typography.headline)
                .monospacedDigit()
            Text("Next season's schedule appears here when \(model.team.league.badge) releases it.")
                .font(Theme.Typography.metadata)
                .foregroundStyle(Theme.Palette.metadata)
                .fixedSize(horizontal: false, vertical: true)
            if !model.games.isEmpty {
                HeaderLink("Full Schedule", identifier: "schedule.full") {
                    showsFullSchedule = true
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Theme.Layout.cardPadding)
        .contentCard()
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("schedule.seasonComplete")
    }

    /// What a schedule with no games says, compact: one line once the feed
    /// has answered with none, or the error and a retry. In a card, where
    /// the small grey line reads on any team's page.
    @ViewBuilder
    private var scheduleStatus: some View {
        if model.scheduleState == .failed {
            SectionStatusView(message: "Couldn't load the schedule") {
                Task { await model.reloadSchedule() }
            }
            .contentCard()
        } else {
            Text("Nothing scheduled")
                .font(Theme.Typography.metadata)
                .foregroundStyle(Theme.Palette.metadata)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(Theme.Layout.cardPadding)
                .contentCard()
                .accessibilityIdentifier("schedule.empty")
        }
    }

    private var scheduleCarousel: some View {
        ScrollView(.horizontal) {
            // Realised on demand: every schedule card mounted eagerly
            // was the reason a quiet Home screen still made hundreds
            // of requests a minute. Every card is one height, so the rail
            // keeps its own as cards are realised.
            LazyHStack(alignment: .top, spacing: Theme.Layout.groupGap) {
                if model.games.isEmpty {
                    // Only while loading: a schedule that answered with
                    // no games, or failed, is `scheduleStatus`'s line.
                    ForEach(0..<5, id: \.self) { _ in
                        LoadingGameView()
                    }
                } else {
                    ForEach(model.games) { game in
                        gameButton(game)
                    }
                }
            }
            .scrollTargetLayout()
        }
        // Open on the last result rather than the next fixture, so the
        // most recent score is the first thing in view. Through the scroll
        // position, which the lazy stack lays out around in its first pass
        // with the cards, rather than `ScrollViewReader.scrollTo` after it:
        // that jump left the card peeking in ahead of the last result a
        // grey shell until it was scrolled off and back (t_c3f79052).
        .scrollPosition(id: $openingGame, anchor: .leading)
        .onChange(of: model.nextGame, initial: true) { _, nextGame in
            let opening = max(nextGame - 1, 0)
            guard model.games.indices.contains(opening) else { return }
            openingGame = model.games[opening].id
        }
        // The cards line up with the page at rest and run off the screen's
        // edge as they scroll.
        .contentMargins(.horizontal, railMargin, for: .scrollContent)
        // A flick comes to rest on a card's leading edge, not mid-card (T-8).
        .scrollTargetBehavior(.viewAligned)
        .scrollIndicators(.hidden)
        .padding(.horizontal, -railMargin)
    }

    /// A game's card as a button that opens its sheet (T-3). No glass: it's
    /// content in a scrolling rail (§5.2).
    private func gameButton(_ game: Game) -> some View {
        Button {
            selectedGame = game
        } label: {
            card(game)
                .contentShape(Theme.Radius.innerShape)
        }
        .buttonStyle(.plain)
        .zoomSource(id: game.id, in: cardZoom)
        .accessibilityLabel(
            game.accessibilitySummary(
                drawLabel: model.team.league.descriptor.drawLabel,
                liveScore: model.liveScores[game.gameID],
                league: model.team.league.descriptor
            )
        )
        .accessibilityIdentifier("schedule.game.\(game.id)")
        // A tap opens the game; the opponent's page is a long press away,
        // and a VoiceOver action through the menu (t_8d15e070).
        .contextMenu {
            if let navigator, !game.opponentID.isEmpty {
                Button {
                    navigator.open(teamID: TeamRef.id(league: model.team.league, espnID: game.opponentID))
                } label: {
                    Label(game.opponent.isEmpty ? "Opponent's Page" : game.opponent, systemImage: "person.3")
                }
                .accessibilityIdentifier("schedule.opponent.\(game.opponentID)")
            }
            // A game still to come can go on the calendar (R-7).
            if CalendarEventBuilder.isUpcoming(game) {
                Button {
                    calendarDraft = CalendarEventBuilder.draft(for: game, team: model.team)
                } label: {
                    Label("Add to Calendar", systemImage: "calendar.badge.plus")
                }
                .accessibilityIdentifier("schedule.calendar.\(game.id)")
            }
        }
    }
}

/// The whole schedule, as a sheet from the Schedule section's "See All"
/// (F6) or a finished season's "Full Schedule" (T8): every game a dated
/// row in one card, opened at the next game (or the last result), each
/// opening its game's sheet. The way to put the remaining games on the
/// calendar (R-7), which the section's header used to hold as an icon
/// menu.
private struct FullScheduleSheet<Detail: View>: View {
    let team: TeamRef
    let games: [Game]
    /// The scores of the games under way, by game id, as the page's model
    /// polls them.
    let liveScores: [String: LiveGameScore]
    /// The game the list opens at.
    let openingIndex: Int
    let detail: (Game) -> Detail

    @State private var selectedGame: Game?

    /// The game at the top of the list.
    @State private var position: Game.ID?

    /// What the last season sync did, or why it couldn't (R-7).
    @State private var calendarMessage: String?

    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.colorScheme) private var colorScheme

    init(
        team: TeamRef,
        games: [Game],
        liveScores: [String: LiveGameScore],
        openingIndex: Int,
        @ViewBuilder detail: @escaping (Game) -> Detail
    ) {
        self.team = team
        self.games = games
        self.liveScores = liveScores
        self.openingIndex = openingIndex
        self.detail = detail
        let opening = min(max(openingIndex, 0), max(games.count - 1, 0))
        self._position = State(initialValue: games.indices.contains(opening) ? games[opening].id : nil)
    }

    /// The games a season sync would write: those still to come with a
    /// real start time (`CalendarEventBuilder.seasonDrafts`).
    private var seasonDrafts: [EventDraft] {
        CalendarEventBuilder.seasonDrafts(for: games, team: team)
    }

    var body: some View {
        NavigationStack {
            ScrollView(.vertical) {
                // Lazy: a baseball season is 162 rows, each with two
                // crests to load.
                LazyVStack(spacing: 0) {
                    ForEach(games) { game in
                        row(game, isLast: game.id == games.last?.id)
                    }
                }
                .scrollTargetLayout()
                .padding(.horizontal, Theme.Layout.cardPadding)
                .padding(.vertical, Theme.Grid.x1)
                .contentCard()
                .padding(Theme.Layout.screenMargin(sizeClass))
                // A readable column on an iPad's page-sized sheet.
                .readableContentWidth(600)
            }
            .scrollPosition(id: $position, anchor: .top)
            .background(Theme.Surface.content)
            .navigationTitle("Schedule")
            .navigationSubtitle(team.displayName)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    TeamSheetCloseButton(identifier: "schedule.full.close")
                }
                if !seasonDrafts.isEmpty {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            syncSeason()
                        } label: {
                            Label("Add Remaining Games", systemImage: "calendar.badge.plus")
                        }
                        .accessibilityIdentifier("schedule.calendar.season")
                    }
                }
            }
        }
        // Full height: a season is a long list (X-9).
        .presentationDetents([.large])
        .presentationSizing(.page)
        .sheet(item: $selectedGame) { game in
            detail(game)
        }
        .alert(
            "Calendar",
            isPresented: Binding(
                get: { calendarMessage != nil },
                set: { if !$0 { calendarMessage = nil } }
            )
        ) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(calendarMessage ?? "")
        }
    }

    /// One game's row: the day, the two sides away over home, and its
    /// status (`ScheduleAgendaContent`). The followed team's own crest on
    /// its line, the opponent's on the other.
    private func row(_ game: Game, isLast: Bool) -> some View {
        let liveScore: LiveGameScore? = liveScores[game.gameID]
        let content = ScheduleAgendaContent(
            game: game,
            teamName: team.shortName,
            league: team.league,
            liveScore: liveScore
        )
        let teamIsHome: Bool = content.teamIsHome
        let surfaceHex: String = GameCardSurface.page.hex(scheme: colorScheme)
        let spoken: String = game.accessibilitySummary(
            drawLabel: team.league.descriptor.drawLabel,
            liveScore: liveScore,
            league: team.league.descriptor
        )
        return AgendaRow(
            dayLabel: content.dayLabel,
            dayNumber: content.dayNumber,
            isToday: content.isToday,
            away: content.away,
            home: content.home,
            status: content.status,
            statusDetail: content.statusDetail,
            outcome: content.outcome,
            isLive: content.isLive,
            showsDivider: !isLast,
            accessibilityLabel: spoken,
            identifier: "schedule.full.game.\(game.id)",
            action: { selectedGame = game }
        ) { side, size in
            if (side == .home) == teamIsHome {
                TeamLogo(team: team, size: size)
            } else {
                HomeOpponentCrest(game: game, league: team.league, size: size, onHex: surfaceHex)
            }
        }
    }

    /// Adds the remaining games to the team's own calendar, or brings the
    /// ones added before up to date: a rescheduled game is moved, never
    /// added twice (R-7).
    private func syncSeason() {
        let drafts = seasonDrafts
        let title = CalendarEventBuilder.calendarTitle(for: team)
        Task {
            do {
                calendarMessage = try await CalendarWriter.syncSeason(drafts, calendarTitle: title).message
            } catch {
                calendarMessage = error.localizedDescription
            }
        }
    }
}

/// The league standings on a team page: the table the followed team plays
/// in, its row picked out in the team's accent (F3).
///
/// A division or other short table shows whole; a longer one shows two
/// places either side of the team (`StandingsGroup.snapshotRows`, T5), and
/// "See All" (F6) or "Full … Standings" opens every table in a sheet
/// (`FullStandingsSheet`), where a league of several tables offers the
/// others.
///
/// The columns follow the standings' kind: a soccer table's wins, draws,
/// losses, goal difference and points; hockey's wins, losses, overtime
/// losses and points; everyone else's wins and losses and games behind; a
/// poll's rank and record. A soccer table marks the zones its feed notes
/// (qualification, relegation) in their colours, and clincher marks are
/// spelled out, in legends beneath.
///
/// The table's caption names the season the tables are for (`"2026-27"`),
/// which is not always the one under way. A college league's rows prefix
/// ranked teams with their poll rank, `"#7 Kansas"` (`PollRanks`, R-5).
///
/// Where the league has more than the team's own table, a switch at the
/// card's head picks between that table and the whole league
/// (`StandingsScope`): every team in one table, or, for a college league,
/// its Top 25 poll. The choice is kept, and is the same for every team.
struct StandingsSection<Player: RosterPlayer>: View {
    let model: TeamModel<Player>
    let team: TeamRef

    /// The league's poll, for a college league; empty otherwise.
    @State private var pollRanks = PollRanks.empty

    /// The league's poll as a table, for a college league's overall view.
    @State private var poll: Standings?

    @State private var showsFullStandings = false

    /// The team's own table, or the whole league.
    @AppStorage(StandingsScope.storageKey) private var scope: StandingsScope = .group

    /// The whole league as one table, with the columns it takes: the
    /// feed's tables merged, or a college league's poll. `nil` where the
    /// team's own table is already all there is.
    private var overall: StandingsOverall? {
        guard let standings = model.standings else { return nil }
        return StandingsOverall.make(standings: standings, poll: poll, league: team.league)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Layout.headerToContent) {
            PageSectionHeader("Standings") {
                if let standings = model.standings, !standings.isEmpty {
                    HeaderLink("See All", identifier: "standings.seeAll") {
                        showsFullStandings = true
                    }
                }
            }

            standingsContent
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentCard()
        }
        .task(id: team.league) {
            pollRanks = await PollRankStore.shared.ranks(for: team.league)
            poll = await downloadPoll(league: team.league)
        }
        .sheet(isPresented: $showsFullStandings) {
            if let standings = model.standings {
                FullStandingsSheet(
                    standings: standings,
                    team: team,
                    pollRanks: pollRanks,
                    overall: overall,
                    opensOnOverall: scope == .overall
                )
                .teamLinksCloseSheet()
            }
        }
    }

    /// The team's table, or what stands in for it while it loads, when the
    /// feed has none, or when it could not be reached.
    @ViewBuilder
    private var standingsContent: some View {
        if let standings = model.standings, let group = standings.teamPageGroup(for: team.espnID) {
            let overall = overall
            VStack(alignment: .leading, spacing: Theme.Grid.x1) {
                if let overall {
                    // The team's own table, or the whole league.
                    Picker("Standings", selection: $scope) {
                        Text(StandingsOverall.groupLabel(group, in: standings, leagueName: team.league.descriptor.displayName))
                            .tag(StandingsScope.group)
                        Text(overall.label)
                            .tag(StandingsScope.overall)
                    }
                    .pickerStyle(.segmented)
                    .accessibilityIdentifier("standings.scope")
                }

                if let overall, scope == .overall {
                    snapshot(of: overall.group, kind: overall.kind, season: standings.seasonLabel, title: nil)
                } else {
                    snapshot(
                        of: group,
                        kind: standings.kind,
                        season: standings.seasonLabel,
                        title: StandingsOverall.groupTitle(group, in: standings)
                    )
                }
            }
            .standingsCardPadding()
        } else {
            switch model.standingsState {
            case .loading:
                // Skeleton rows, as the other sections load (X-6).
                StandingsSkeleton()
                    .standingsCardPadding()
            case .loaded:
                SectionStatusView(message: "No standings yet")
            case .failed:
                SectionStatusView(message: "Couldn't load the standings") {
                    Task { await model.reloadStandings() }
                }
            }
        }
    }

    /// The table as the page shows it: whole, or the rows around the team
    /// with the way to the rest beneath.
    private func snapshot(of group: StandingsGroup, kind: StandingsKind, season: String, title: String?) -> some View {
        let rows = group.snapshotRows(around: team.espnID)
        let isSnapshot = rows.count < group.entries.count
        return VStack(alignment: .leading, spacing: Theme.Grid.x1) {
            StandingsTable(
                kind: kind,
                group: group,
                league: team.league,
                followedID: team.espnID,
                accent: TeamColors.accent(for: team),
                pollRanks: pollRanks,
                rows: rows,
                season: season,
                footnote: isSnapshot ? snapshotNote(group: group) : nil,
                title: title
            )

            if isSnapshot {
                HeaderLink(
                    "Full \(title ?? group.shortTitle(kind: kind, leagueName: team.league.descriptor.displayName)) Standings",
                    identifier: "standings.full"
                ) {
                    showsFullStandings = true
                }
            }
        }
    }

    /// What a snapshot leaves out: "Showing 2 places either side of the
    /// Royals", or the top rows of a table without the team.
    private func snapshotNote(group: StandingsGroup) -> String {
        let shown = StandingsGroup.snapshotReach * 2 + 1
        guard group.entries.contains(where: { $0.teamID == team.espnID }) else {
            return "Showing the top \(shown)"
        }
        // "the Royals", but a club goes by its name alone: "Freiburg".
        let name = team.league.descriptor.kind == .soccer ? team.shortName : "the \(team.shortName)"
        return "Showing \(StandingsGroup.snapshotReach) places either side of \(name)"
    }
}

/// The whole league as one table, beside a team's own on its Standings
/// card: the table, the columns it takes, and what the card's switch and
/// the full sheet's menu call it.
struct StandingsOverall: Hashable, Sendable {
    let group: StandingsGroup
    let kind: StandingsKind
    /// The switch's word for it: "Overall", or "Top 25" for a poll.
    let label: String
    /// Its name among the tables in the full sheet's menu.
    let menuTitle: String

    /// The overall view for `standings`: its tables merged into one under
    /// the league's name (`Standings.overallGroup`); else, for a college
    /// league, `poll`; else none. A league whose standings are already a
    /// poll, or one table, has none.
    static func make(standings: Standings, poll: Standings?, league: LeagueID) -> StandingsOverall? {
        guard standings.kind != .rankings else { return nil }
        let name = league.descriptor.displayName
        if let merged = standings.overallGroup(named: name) {
            return StandingsOverall(group: merged, kind: standings.kind, label: "Overall", menuTitle: "Overall (\(name))")
        }
        guard standings.groups.filter({ !$0.entries.isEmpty }).count > 1,
              let poll, poll.kind == .rankings,
              let group = poll.groups.first(where: { !$0.entries.isEmpty })
        else { return nil }
        return StandingsOverall(group: group, kind: .rankings, label: "Top 25", menuTitle: group.name)
    }

    /// The switch's word for the team's own table: its short name, "AFC",
    /// "Big 12", "AL"; and for a conference of a league that keeps a
    /// points table, the conference's, "West", where the table's own
    /// short title would be the league's.
    static func groupLabel(_ group: StandingsGroup, in standings: Standings, leagueName: String) -> String {
        let kind: StandingsKind = standings.kind == .pointsTable && standings.groups.count > 1 ? .records : standings.kind
        return group.shortTitle(kind: kind, leagueName: leagueName)
    }

    /// The caption's name for one of the feed's own tables: the table's
    /// name where a league that keeps a points table has several (the
    /// Western Conference, not "MLS" again); `nil` to leave it to the
    /// table (`StandingsGroup.title`).
    static func groupTitle(_ group: StandingsGroup, in standings: Standings) -> String? {
        guard standings.kind == .pointsTable, standings.groups.count > 1, !group.name.isEmpty else { return nil }
        return group.name
    }
}

/// Every table in a league's standings, as a sheet from a team page's
/// Standings section (T5): the team's own table first on screen, the
/// others a pick away from the menu, each whole.
private struct FullStandingsSheet: View {
    let standings: Standings
    let team: TeamRef
    let pollRanks: PollRanks
    /// The whole league as one table (`StandingsOverall`), offered with
    /// the feed's own; `nil` where there is none.
    var overall: StandingsOverall? = nil
    /// Whether the sheet opens on `overall`, as the card it came from was
    /// showing it, rather than on the team's own table.
    var opensOnOverall = false

    /// The table on show, when the reader has picked one other than the
    /// one the sheet opened on.
    @State private var selectedGroupID: StandingsGroup.ID?

    @Environment(\.horizontalSizeClass) private var sizeClass

    /// The table on show and the columns it takes: the reader's pick, else
    /// the one the sheet opened on (the whole league's, or the team's
    /// own), else the first.
    private var shown: (group: StandingsGroup, kind: StandingsKind, title: String?)? {
        let pickedID = selectedGroupID ?? (opensOnOverall ? overall?.group.id : nil)
        if let overall, pickedID == overall.group.id {
            return (overall.group, overall.kind, nil)
        }
        let picked = pickedID.flatMap { id in standings.groups.first { $0.id == id } }
        guard let group = picked ?? standings.teamPageGroup(for: team.espnID) else { return nil }
        return (group, standings.kind, StandingsOverall.groupTitle(group, in: standings))
    }

    var body: some View {
        NavigationStack {
            ScrollView(.vertical) {
                if let shown {
                    StandingsTable(
                        kind: shown.kind,
                        group: shown.group,
                        league: team.league,
                        followedID: team.espnID,
                        accent: TeamColors.accent(for: team),
                        pollRanks: pollRanks,
                        season: standings.seasonLabel,
                        title: shown.title
                    )
                    .standingsCardPadding()
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentCard()
                    .padding(Theme.Layout.screenMargin(sizeClass))
                    .readableContentWidth(600)
                }
            }
            .background(Theme.Surface.content)
            .navigationTitle("Standings")
            .navigationSubtitle(standings.seasonLabel)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    TeamSheetCloseButton(identifier: "standings.full.close")
                }
                // Picks the table on show: filters in place, so an icon (F6).
                if standings.groups.count > 1 || overall != nil {
                    ToolbarItem(placement: .topBarTrailing) {
                        Menu {
                            if let overall {
                                Button(overall.menuTitle) { selectedGroupID = overall.group.id }
                            }
                            ForEach(standings.groups) { group in
                                Button(group.name) { selectedGroupID = group.id }
                            }
                        } label: {
                            Label("Select standings group", systemImage: "rectangle.stack")
                        }
                        .accessibilityIdentifier("standings.group")
                    }
                }
            }
        }
        .presentationDetents([.large])
        .presentationSizing(.page)
    }
}

/// One standings table, drawn in the columns its kind keeps: all its rows,
/// or the run of them `rows` names (a team page's snapshot, T5), each
/// ranked by its place in the whole table. Its caption is a header's row
/// of its own, so the card around it pads its top less than its sides
/// (`standingsCardPadding()`).
private struct StandingsTable: View {
    let kind: StandingsKind
    let group: StandingsGroup
    let league: LeagueID
    let followedID: String
    /// The followed team's accent (`TeamColors.accent(for:)`, F3), which
    /// tints and outlines its row so it stays visible in dark mode too.
    let accent: Color
    /// The league's poll, whose ranks prefix the team names (R-5). A poll
    /// table already ranks its rows in the # column, so it prefixes none.
    var pollRanks: PollRanks = .empty
    /// The rows shown, by index into `group.entries`; all of them when
    /// `nil`.
    var rows: Range<Int>? = nil
    /// The season the table is for, after its name in the caption.
    var season: String = ""
    /// A line under the legends, such as what a snapshot leaves out.
    var footnote: String? = nil
    /// The caption's name for the table, where it isn't the one the group
    /// would give itself (`StandingsGroup.title`): a conference of a
    /// league that keeps a points table.
    var title: String? = nil

    /// The rows on show, each with its index in the whole table.
    private var shownEntries: [(offset: Int, element: StandingsEntry)] {
        let all = Array(group.entries.enumerated())
        guard let rows else { return all.map { (offset: $0.offset, element: $0.element) } }
        let clamped = rows.clamped(to: all.indices)
        return all[clamped].map { (offset: $0.offset, element: $0.element) }
    }

    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Opens a row's team page (t_8d15e070); absent in previews.
    @Environment(TeamNavigator.self) private var navigator: TeamNavigator?

    /// A row's crest, which scales with the team name beside it (B-3).
    @ScaledMetric(relativeTo: .subheadline) private var crestSize: CGFloat = Theme.Layout.Crest.s

    /// A row's height, at least: a table's dense row, growing with the
    /// text.
    @ScaledMetric(relativeTo: .subheadline) private var rowHeight: CGFloat = Theme.Layout.Row.dense

    /// The followed team's row, in the table's coordinate space
    /// (`"standings.table"`), for the one band of team colour drawn
    /// behind it (`followedBand`).
    @State private var followedRowFrame: CGRect?

    /// A numeric column: its heading, how VoiceOver reads a value in it
    /// ("8 wins", "games behind 2.5"), and each row's value.
    private struct Column {
        let title: String
        let spoken: (String) -> String
        let value: (StandingsEntry) -> String
    }

    private var columns: [Column] {
        let wins = Column(title: "W", spoken: { "\($0) wins" }) { "\($0.record.wins)" }
        let losses = Column(title: "L", spoken: { "\($0) losses" }) { "\($0.record.losses)" }
        let points = Column(title: "Pts", spoken: { "\($0) points" }) { $0.record.points.map(String.init) ?? "" }

        switch kind {
        case .pointsTable:
            return [
                wins,
                Column(title: "D", spoken: { "\($0) draws" }) { "\($0.record.ties)" },
                losses,
                Column(title: "GD", spoken: { "goal difference \($0)" }) { $0.goalDifference },
                points,
            ]
        case .records where group.entries.first?.record.format == .winLossOvertimeLoss:
            let otl = Column(title: "OTL", spoken: { "\($0) overtime losses" }) { "\($0.record.overtimeLosses)" }
            return [wins, losses, otl, points] + extraColumns
        case .records:
            var columns = [wins, losses]
            // Ties only where someone has one (an NFL or college season).
            if group.entries.contains(where: { $0.record.ties > 0 }) {
                columns.append(Column(title: "T", spoken: { "\($0) ties" }) { "\($0.record.ties)" })
            }
            columns.append(Column(title: "GB", spoken: { "games behind \($0)" }) { $0.gamesBehind })
            return columns + extraColumns
        case .rankings:
            return [Column(title: "Record", spoken: { "record \($0)" }) { $0.record.summary }]
        }
    }

    /// The conference-record and streak columns, after the table's own,
    /// where the feed fills them in (R-5). See
    /// `StandingsGroup.extraColumns(kind:isAccessibilitySize:)`.
    private var extraColumns: [Column] {
        group.extraColumns(kind: kind, isAccessibilitySize: dynamicTypeSize.isAccessibilitySize).map { extra -> Column in
            switch extra {
            case .conferenceRecord:
                return Column(title: "Conf", spoken: { "conference record \($0)" }) { $0.conferenceRecord }
            case .streak:
                return Column(title: "Strk", spoken: { "streak \($0)" }) { $0.streak }
            }
        }
    }

    /// The table's name and, where the name doesn't already say it, the
    /// season it's for: `"AFC West"` and `"2026"`.
    private var caption: (title: String, season: String?) {
        let title = title ?? group.title(kind: kind, leagueName: league.descriptor.displayName)
        let season = season.trimmingCharacters(in: .whitespaces)
        // A soccer table's season already leads its feed name.
        guard !season.isEmpty, !title.contains(season) else { return (title, nil) }
        return (title, season)
    }

    var body: some View {
        let columns = columns
        let shown = shownEntries
        let zones = group.zones
        let clinchers = StandingsClincher.legend(for: shown.map(\.element))
        let caption = caption
        VStack(alignment: .leading, spacing: Theme.Grid.x1) {
            VStack(alignment: .leading, spacing: 0) {
                GroupHeader(caption.title, detail: caption.season)
                    .accessibilityIdentifier("standings.season")

                // Too wide for the screen at accessibility sizes: it
                // scrolls sideways rather than squeezing the team names
                // out.
                table(columns, rows: shown, zoned: !zones.isEmpty)
                    .scrollsSidewaysAtAccessibilitySizes()
            }

            if !zones.isEmpty {
                legend(zones)
            }

            // What the clincher marks mean, the marks on show only (T5).
            let notes = clinchers + [footnote].compactMap { $0 }
            if !notes.isEmpty {
                Text(notes.joined(separator: " · "))
                    .font(Theme.Typography.metadata)
                    .foregroundStyle(Theme.Palette.metadata)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("standings.clinchers")
            }
        }
        // A table no wider than reads across (T10): on an iPad's page the
        // names and their figures drifted 600 pt apart.
        .frame(maxWidth: 600, alignment: .leading)
    }

    /// What each zone's bar means, one line per zone, top of the table
    /// first (C-2).
    private func legend(_ zones: [StandingsZone]) -> some View {
        VStack(alignment: .leading, spacing: Theme.Grid.half) {
            ForEach(zones, id: \.note) { zone in
                Text(zone.note)
                    .font(Theme.Typography.metadata)
                    .foregroundStyle(Theme.Palette.metadata)
                    .padding(.leading, Theme.Grid.x1)
                    .overlay(alignment: .leading) {
                        ZoneBar(colorHex: zone.colorHex)
                    }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("standings.legend")
    }

    /// The table's `rows`. A `zoned` table insets the rank column, marked
    /// rows or not, to leave room for the zone bars and keep it in line.
    private func table(_ columns: [Column], rows: [(offset: Int, element: StandingsEntry)], zoned: Bool) -> some View {
        Grid(alignment: .leading, horizontalSpacing: Theme.Grid.x1, verticalSpacing: 0) {
            GridRow {
                Text("#")
                    .padding(.leading, zoned ? Theme.Grid.x1 : 0)
                Text("Team")
                    .frame(maxWidth: .infinity, alignment: .leading)
                ForEach(columns.indices, id: \.self) { index in
                    Text(columns[index].title)
                        .gridColumnAlignment(.trailing)
                }
            }
            .font(Theme.Typography.label)
            .foregroundStyle(Theme.Palette.metadata)
            .frame(minHeight: rowHeight)
            // Each row says its own columns (`accessibilityLabel(for:)`).
            .accessibilityHidden(true)

            ForEach(rows, id: \.element.id) { position, entry in
                let followed = entry.teamID == followedID
                let rank = entry.rank ?? position + 1
                GridRow {
                    // The zone bar runs the row's full height: the cell is
                    // stretched to the row's tallest first.
                    Text("\(rank)")
                        .foregroundStyle(Theme.Palette.metadata)
                        .padding(.leading, zoned ? Theme.Grid.x1 : 0)
                        .frame(maxHeight: .infinity)
                        .overlay(alignment: .leading) {
                            if let zone = entry.zone {
                                ZoneBar(colorHex: zone.colorHex)
                            }
                        }
                        // As tall as the row, so its frame is the row's
                        // for the followed team's band.
                        .onGeometryChange(for: CGRect.self) { proxy in
                            proxy.frame(in: .named("standings.table"))
                        } action: { frame in
                            if followed { followedRowFrame = frame }
                        }
                        .accessibilityHidden(true)
                    teamCell(entry, rank: rank, followed: followed, columns: columns)
                    ForEach(columns.indices, id: \.self) { index in
                        Text(columns[index].value(entry))
                            .accessibilityHidden(true)
                    }
                }
                .font(followed ? Theme.Typography.rowEmphasized : Theme.Typography.row)
                .monospacedDigit()
                .frame(minHeight: rowHeight)
                // Another team's row opens its page (t_8d15e070).
                .contentShape(.rect)
                .onTapGesture {
                    open(entry)
                }
            }
        }
        .coordinateSpace(.named("standings.table"))
        // One band behind the followed team's whole row: a background on a
        // grid row is each cell's, which broke it into a rectangle per
        // cell with the column spacing between.
        .background(alignment: .topLeading) {
            followedBand
        }
    }

    /// A row's crest and name, with the followed team's mark and any
    /// clincher mark after it: the row's one element to VoiceOver.
    private func teamCell(_ entry: StandingsEntry, rank: Int, followed: Bool, columns: [Column]) -> some View {
        HStack(spacing: Theme.Grid.x1) {
            TeamLogo(team: crestTeam(for: entry), size: crestSize)
            Text(rowName(entry))
                .lineLimit(1)
            // After the name, so the names stay in one column.
            if followed {
                FollowedMarker()
            }
            // Spelled out in the legend beneath (T5); readable grey, not
            // tertiary, as it carries information.
            if !entry.clincher.isEmpty {
                Text(entry.clincher)
                    .font(Theme.Typography.label)
                    .foregroundStyle(Theme.Palette.metadata)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        // The whole row to VoiceOver, as one element: its rank, team and
        // columns, "9th, Kansas, 0 wins, 0 losses", and a tap's action. A
        // grid row can't be one element itself, so the team's cell speaks
        // for it and the others are hidden.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityLabel(for: entry, rank: rank, columns: columns))
        .accessibilityAddTraits(followed ? .isSelected : [])
        .accessibilityAddTraits(opensPage(entry) ? .isButton : [])
        // The zone the bar shows by colour alone.
        .accessibilityValue(entry.zone?.note ?? "")
        .accessibilityAction {
            open(entry)
        }
        .accessibilityIdentifier("standings.team.\(entry.teamID)")
    }

    /// The followed team's row picked out in a faint wash of its accent
    /// and an outline in it, the table's full width and a little past its
    /// text either side (F3: an accent that clears 3:1 on the card in dark
    /// mode as in light, where the Royals' own blue vanished); nothing
    /// when the rows on show don't hold the team.
    @ViewBuilder
    private var followedBand: some View {
        if let frame = followedRowFrame, shownEntries.contains(where: { $0.element.teamID == followedID }) {
            let shape = Theme.Radius.badgeShape
            shape
                .fill(accent.opacity(Theme.selectionWashOpacity(contrast: contrast)))
                .overlay {
                    shape.strokeBorder(accent, lineWidth: 1)
                }
                .frame(height: frame.height)
                .padding(.horizontal, -Theme.Grid.half)
                .offset(y: frame.minY)
                .accessibilityHidden(true)
        }
    }

    /// "9th, #7 Kansas, 10 wins, 6 losses, games behind 2": a row's rank,
    /// team and columns, each value with its column's name, skipping the
    /// cells the feed left blank ("" or "-").
    private func accessibilityLabel(for entry: StandingsEntry, rank: Int, columns: [Column]) -> String {
        let values = columns.compactMap { column -> String? in
            let value = column.value(entry)
            guard !value.isEmpty, value != "-", value != "–", value != "—" else { return nil }
            return column.spoken(value)
        }
        return ([ordinalString(rank), rowName(entry)] + values).joined(separator: ", ")
    }

    /// The row's team name, `"#7 Kansas"` when the league's poll ranks it.
    /// A poll's own table shows the rank in its # column instead.
    private func rowName(_ entry: StandingsEntry) -> String {
        let name = entry.shortName.isEmpty ? entry.name : entry.shortName
        guard kind != .rankings else { return name }
        return pollRanks.prefixed(name, teamID: entry.teamID)
    }

    /// Whether a tap on the row opens its team's page: any team but the
    /// one whose page this is.
    private func opensPage(_ entry: StandingsEntry) -> Bool {
        navigator != nil && !entry.teamID.isEmpty && entry.teamID != followedID
    }

    private func open(_ entry: StandingsEntry) {
        guard opensPage(entry), let navigator else { return }
        navigator.open(teamID: TeamRef.id(league: league, espnID: entry.teamID))
    }

    /// A stand-in `TeamRef` for drawing a row's crest through `TeamLogo`,
    /// which falls back to a monogram when the feed gives no crest.
    private func crestTeam(for entry: StandingsEntry) -> TeamRef {
        TeamRef(
            league: league, espnID: entry.teamID,
            displayName: entry.name, shortName: entry.shortName,
            abbreviation: entry.abbreviation, location: "",
            colorHex: "", alternateColorHex: "",
            logoURL: entry.logoURL, logoDarkURL: nil, logoAsset: nil
        )
    }
}

private extension View {
    /// A card's padding around a `StandingsTable`: the card's own at the
    /// sides and foot, and less above the caption's row.
    func standingsCardPadding() -> some View {
        padding(.horizontal, Theme.Layout.cardPadding)
            .padding(.top, Theme.Grid.x1)
            .padding(.bottom, Theme.Layout.cardPadding)
    }
}

/// The standings while they load: a table's worth of skeleton rows — rank,
/// crest, name, figures — in the pulse the other sections' placeholders
/// take (X-6), where a spinner sat alone. "Loading" to VoiceOver.
private struct StandingsSkeleton: View {
    /// As a row's crest and height (`StandingsTable`).
    @ScaledMetric(relativeTo: .subheadline) private var crestSize: CGFloat = Theme.Layout.Crest.s
    @ScaledMetric(relativeTo: .subheadline) private var rowHeight: CGFloat = Theme.Layout.Row.dense
    @ScaledMetric(relativeTo: .subheadline) private var lineHeight: CGFloat = 16

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            LoadingView()
                .frame(width: 120, height: lineHeight)
                .frame(minHeight: Theme.Layout.headerHeight)

            ForEach(0..<6, id: \.self) { _ in
                HStack(spacing: Theme.Grid.x1) {
                    LoadingView()
                        .frame(width: 16, height: lineHeight)
                    HStack(spacing: Theme.Grid.x1) {
                        LoadingViewCircle()
                            .frame(width: crestSize, height: crestSize)
                        LoadingView()
                            .frame(height: lineHeight)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    LoadingView()
                        .frame(width: 64, height: lineHeight)
                }
                .frame(minHeight: rowHeight)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Loading"))
    }
}

/// A zone's mark: a thin bar in the feed's colour down the leading edge of
/// a table row or legend line, as tall as whatever it is laid over.
private struct ZoneBar: View {
    let colorHex: String

    var body: some View {
        Capsule()
            .fill(Color(hexString: colorHex))
            .frame(width: Theme.Grid.half)
            .accessibilityHidden(true)
    }
}

/// A stretch of a soccer table the feed annotates — `"Champions League"`
/// at the top, `"Relegation"` at the foot — and the colour it marks it in.
struct StandingsZone: Hashable, Sendable {
    let note: String
    /// Six hex digits, as `StandingsEntry.noteColorHex` keeps them.
    let colorHex: String
}

extension StandingsEntry {
    /// The zone the row is in, or `nil` where the feed marks none (or gives
    /// no colour to mark it in).
    var zone: StandingsZone? {
        guard !note.isEmpty, !noteColorHex.isEmpty else { return nil }
        return StandingsZone(note: note, colorHex: noteColorHex)
    }
}

/// A standings column a table draws only where the feed fills it in (R-5).
enum StandingsExtraColumn: Hashable, Sendable {
    /// The record against the team's own conference, "Conf": `"8-10"`.
    case conferenceRecord
    /// The current run, "Strk": `"W4"`.
    case streak
}

extension StandingsGroup {
    /// The optional columns this table draws after its own, in order:
    /// conference record, then streak, each only when some row has a value
    /// for it. A record table only (basketball, football, hockey): a soccer
    /// table already fills the width with its five, and a poll keeps no
    /// such columns. None at accessibility text sizes, where the table
    /// keeps today's columns and already scrolls sideways.
    func extraColumns(kind: StandingsKind, isAccessibilitySize: Bool) -> [StandingsExtraColumn] {
        guard kind == .records, !isAccessibilitySize else { return [] }
        var columns: [StandingsExtraColumn] = []
        if entries.contains(where: { !$0.conferenceRecord.isEmpty }) {
            columns.append(.conferenceRecord)
        }
        if entries.contains(where: { !$0.streak.isEmpty }) {
            columns.append(.streak)
        }
        return columns
    }

    /// The table's zones for its legend: each note once, in the order the
    /// rows first reach it, top of the table first.
    var zones: [StandingsZone] {
        var seen = Set<String>()
        return entries.compactMap(\.zone).filter { seen.insert($0.note).inserted }
    }

    /// The table's name on screen. A soccer feed names its one table after
    /// the season (`"2026-27 German Bundesliga"`), so a points table goes
    /// by the league's own name (`"Bundesliga"`) where there is one; a
    /// conference, division or poll keeps the feed's name.
    func title(kind: StandingsKind, leagueName: String?) -> String {
        guard kind == .pointsTable, let leagueName, !leagueName.isEmpty else { return name }
        return leagueName
    }
}

/// Which of a team's stories its page lists, and in what order (T7).
enum TeamPageNews {
    /// The most stories the section lists before "More … News".
    static let shownCount = 4

    /// `articles` with the stories tagged with `teamID` first, each group
    /// in the feed's order: a league-wide preview mentions the team only
    /// in passing, where a story tagged with it is about it.
    static func ordered(_ articles: [News], teamID: String) -> [News] {
        let tagged = articles.filter { article in article.teams.contains { $0.espnID == teamID } }
        let untagged = articles.filter { article in !article.teams.contains { $0.espnID == teamID } }
        return tagged + untagged
    }
}

extension TeamPageNews {
    /// A story's source line: its outlet and its age, "ESPN · 3 hours
    /// ago"; the age alone where the feed named no outlet.
    static func byline(for article: News) -> String {
        let age = article.publishedAt.formatted(.relative(presentation: .named))
        let source = article.source.trimmingCharacters(in: .whitespaces)
        return source.isEmpty ? age : "\(source) · \(age)"
    }
}

/// The news on a team page: up to `TeamPageNews.shownCount` of the team's
/// latest stories, those tagged with the team first: the first as a photo
/// with its headline on it, the rest as rows on the page, then "More
/// <Team> News" for the rest (T7).
struct NewsSection<Player: RosterPlayer>: View {
    let model: TeamModel<Player>
    let teamColor: Color

    /// The most stories the section lists while collapsed. Computed: a
    /// generic type can't store a static.
    static var shownCount: Int { TeamPageNews.shownCount }

    @State private var selectedArticle: News?

    /// Whether the reader asked for the rest of the stories.
    @State private var showsAll = false

    /// Opens a team a story is about (t_8d15e070); absent in previews.
    @Environment(TeamNavigator.self) private var navigator: TeamNavigator?

    private var settings = AdaptiveSettings()

    /// Where an article's sheet zooms from: its card (X-13).
    @Namespace private var cardZoom

    init(model: TeamModel<Player>, teamColor: Color) {
        self.model = model
        self.teamColor = teamColor
    }

    private func setShowsAll(_ value: Bool) {
        withAnimation(Theme.Motion.animation(Theme.Motion.stateChange, reduceMotion: settings.reduceMotion)) {
            showsAll = value
        }
    }

    var body: some View {
        let ordered = TeamPageNews.ordered(model.articles, teamID: model.team.espnID)
        let hasMore = ordered.count > Self.shownCount
        let shown: [News] = showsAll ? ordered : Array(ordered.prefix(Self.shownCount))
        VStack(alignment: .leading, spacing: Theme.Layout.headerToContent) {
            PageSectionHeader("News")

            if model.articles.isEmpty {
                placeholder
            } else {
                stories(shown, hasMore: hasMore)
            }
        }
        .sheet(item: $selectedArticle) { article in
            NewsDetailView(article: article, color: teamColor)
                .zoomTransition(sourceID: article.id, in: cardZoom)
        }
    }

    /// What stands in for the stories while they load, when the feed has
    /// none, or when it could not be reached.
    @ViewBuilder
    private var placeholder: some View {
        switch model.newsState {
        case .loading:
            VStack(spacing: Theme.Layout.cardGap) {
                ForEach(0..<Self.shownCount, id: \.self) { _ in
                    LoadingNewsView()
                }
            }
        case .loaded:
            SectionStatusView(message: "No news right now")
                .contentCard()
        case .failed:
            SectionStatusView(message: "Couldn't load the news") {
                Task { await model.reloadNews() }
            }
            .contentCard()
        }
    }

    /// The stories on show, the first leading with its photo, and the way
    /// to the rest as the list's last row.
    private func stories(_ shown: [News], hasMore: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(shown.enumerated()), id: \.element.id) { index, article in
                articleButton(article) {
                    story(article, isLead: index == 0, isLast: index == shown.count - 1)
                }
            }

            if hasMore {
                HeaderLink(
                    showsAll ? "Show Fewer Stories" : "More \(model.team.shortName) News",
                    showsChevron: !showsAll,
                    identifier: "news.more"
                ) {
                    setShowsAll(!showsAll)
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    /// One story as drawn: the lead as its photo with the headline and the
    /// team's byline in white over it, any other as a row.
    @ViewBuilder
    private func story(_ article: News, isLead: Bool, isLast: Bool) -> some View {
        if isLead {
            let team = model.team
            NewsLeadCard(headline: article.title, imageURL: article.urlToImage, action: nil) {
                CrestByline(team: team.shortName, detail: TeamPageNews.byline(for: article), color: Color.white) { size in
                    // The crest drawn for a dark ground: the photo's scrim.
                    TeamLogo(team: team, size: size, forceVariant: TeamColors.logoVariant(for: team, onBackground: "000000"))
                }
            }
        } else {
            NewsView(article: article, team: model.team, showsDivider: !isLast)
        }
    }

    private func articleButton<Story: View>(_ article: News, @ViewBuilder label: () -> Story) -> some View {
        Button {
            selectedArticle = article
        } label: {
            label()
        }
        .buttonStyle(.plain)
        .zoomSource(id: article.id, in: cardZoom)
        .accessibilityIdentifier("news.article")
        // A tap opens the story; the teams it's about are a long press
        // away, and VoiceOver actions through the menu (t_8d15e070).
        .contextMenu {
            if let navigator {
                ForEach(article.teams) { team in
                    Button {
                        navigator.open(teamID: TeamRef.id(league: model.team.league, espnID: team.espnID))
                    } label: {
                        Label(team.name, systemImage: "person.3")
                    }
                }
            }
        }
    }
}

/// What a team page's header says under the team's name, on two lines in
/// one template for every team (T1): the record and the team's place in
/// its table, `"4-0 · 1st AFC West"`; then the last five results and the
/// next game, `"Next vs Chargers · Sun, Oct 18"`, or `"Season complete"`.
/// Each is `nil` until its feed has something to say.
struct TeamHeaderSummary: Equatable, Sendable {
    /// The season record so far, `"10-6"`, in its sport's shape.
    var record: String?
    /// The team's place in its table, short enough to sit beside the record
    /// on one line: `"1st AFC West"` in a division, `"13th in AL"`,
    /// `"15th in West"`, or its poll rank, `"No. 5 in AP Top 25"`.
    var standing: String?
    /// The next game still to be played, `"vs Raiders · Sun, Oct 12"`.
    var nextGame: String?
    /// The last five decided league games, oldest first, drawn as W/D/L
    /// capsules beside the next game (`scheduleForm`, R-5). Empty before any.
    var form: [Record.Outcome]
    /// Whether the season is over (`seasonComplete`, T8).
    var seasonComplete: Bool

    /// How long after a schedule's last game, every game played, the season
    /// counts as over: past a playoff team's wait for its next round, so a
    /// schedule whose postseason isn't listed yet doesn't read as done.
    static let settledInterval: TimeInterval = 14 * 24 * 60 * 60

    init(
        record: String? = nil,
        standing: String? = nil,
        nextGame: String? = nil,
        form: [Record.Outcome] = [],
        seasonComplete: Bool = false
    ) {
        self.record = record
        self.standing = standing
        self.nextGame = nextGame
        self.form = form
        self.seasonComplete = seasonComplete
    }

    /// The summary from a team page's model: `record` as the schedule
    /// section counts it, the team's row in `standings`, `games[nextGame]`
    /// if it's still to be played, and the form from the same games the
    /// record is counted from. `scheduleLoaded` is whether the schedule
    /// feed has answered, without which an empty schedule says nothing.
    init(
        team: TeamRef,
        games: [Game],
        nextGame: Int,
        record: Record,
        standings: Standings?,
        scheduleLoaded: Bool = true,
        now: Date = Date()
    ) {
        let standingsRecord = standings.flatMap { Self.standingsRecord(of: team.espnID, in: $0) }
        self.record = Self.headerRecord(
            scheduleRecord: record,
            hasGames: !games.isEmpty,
            standingsRecord: standingsRecord
        )
        self.standing = standings.flatMap {
            Self.standing(of: team.espnID, in: $0, leagueName: team.league.descriptor.displayName)
        }
        self.nextGame = Self.upcoming(games: games, nextGame: nextGame)
        self.form = scheduleForm(games: games, league: team.league)
        self.seasonComplete = Self.seasonComplete(
            games: games,
            nextGame: nextGame,
            standingsRecord: standingsRecord,
            scheduleLoaded: scheduleLoaded,
            now: now
        )
    }

    /// `"Last 5: won, won, lost, drew, won"`, oldest first, for VoiceOver;
    /// `nil` with no form.
    var formAccessibilityLabel: String? {
        guard !form.isEmpty else { return nil }
        return "Last \(form.count): " + form.map(\.spokenName).joined(separator: ", ")
    }

    /// The header's first line, the record and standing, `"10-6 · 2nd AFC
    /// West"`.
    var recordLine: String? {
        let parts = [record, standing].compactMap { $0 }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    /// The words on the header's second line, after the form: `"Next vs
    /// Raiders · Sun, Oct 12"`, else `"Season complete"` once it is, else
    /// `nil`.
    var detailLine: String? {
        if let nextGame { return "Next \(nextGame)" }
        return seasonComplete ? "Season complete" : nil
    }

    /// The team's place in the table that holds it, or `nil` where the
    /// feed ranks nobody yet: `"1st AFC West"` in a division, `"13th in
    /// AL"` or `"3rd in Bundesliga"` in anything wider, by the table's
    /// short title (`StandingsGroup.shortTitle(kind:leagueName:)`), so the
    /// line fits beside the record without wrapping.
    static func standing(of teamID: String, in standings: Standings, leagueName: String? = nil) -> String? {
        guard let group = standings.group(containing: teamID),
              let rank = group.entries.first(where: { $0.teamID == teamID })?.rank,
              rank > 0
        else { return nil }
        let title = group.shortTitle(kind: standings.kind, leagueName: leagueName)
        switch standings.kind {
        case .rankings:
            return "No. \(rank) in \(title)"
        case .pointsTable, .records:
            return StandingsGroup.isDivisionTitle(title)
                ? "\(ordinalString(rank)) \(title)"
                : "\(ordinalString(rank)) in \(title)"
        }
    }

    /// The record the header shows: the schedule's, once a game of it has
    /// been played. Before that (an empty schedule, or a new season's with
    /// nothing played yet) the standings row's, while it still has one:
    /// the season just finished, which is the table the standing beside
    /// it is from. The Royals in winter read "0-0 · 13th in AL", a new
    /// season's record against last season's place.
    static func headerRecord(scheduleRecord: Record, hasGames: Bool, standingsRecord: String?) -> String? {
        guard hasGames else { return standingsRecord }
        if scheduleRecord.gamesPlayed == 0, let standingsRecord {
            return standingsRecord
        }
        return scheduleRecord.summary
    }

    /// The team's record as its standings row gives it, for a team whose
    /// schedule is empty (a season over: the Royals' 69-93 in October), or
    /// `nil` where the row has no games yet or the table is a poll.
    static func standingsRecord(of teamID: String, in standings: Standings) -> String? {
        guard standings.kind != .rankings,
              let record = standings.entry(for: teamID)?.record,
              record.gamesPlayed > 0
        else { return nil }
        return record.summary
    }

    /// `"vs Raiders · Sun, Oct 12"` (`"at"` away from home) for the game at
    /// `nextGame`, or `nil` once the season's last game is played.
    static func upcoming(games: [Game], nextGame: Int) -> String? {
        guard games.indices.contains(nextGame) else { return nil }
        let game = games[nextGame]
        guard !game.completed, !game.cancelled, !game.postponed, !game.opponent.isEmpty else { return nil }
        let date = game.dateAsDate.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())
        return "\(game.gameHome ? "vs" : "at") \(game.opponent) · \(date)"
    }

    /// Whether the team's season is over (T8), once the schedule feed has
    /// answered (`scheduleLoaded`): a schedule already empty whose
    /// standings row has a record (`standingsRecord`, the Royals in
    /// October), or one with nothing left to play — every game played,
    /// called off or postponed — whose last game is `settledInterval` past.
    static func seasonComplete(
        games: [Game],
        nextGame: Int,
        standingsRecord: String?,
        scheduleLoaded: Bool,
        now: Date
    ) -> Bool {
        guard scheduleLoaded else { return false }
        if games.isEmpty { return standingsRecord != nil }
        guard upcoming(games: games, nextGame: nextGame) == nil,
              games.allSatisfy({ $0.completed || $0.cancelled || $0.postponed }),
              let last = games.filter(\.completed).map(\.dateAsDate).max()
        else { return false }
        return now.timeIntervalSince(last) >= settledInterval
    }
}

/// What the chip at the foot of a team page's hero says: the team's next
/// game, the one under way, or, once the schedule has run out, the result
/// it ended on. Worked out from the schedule feed's fields, as a game's
/// card is (`GameCardContent`), so the tests can check it.
struct TeamHeroChipContent: Equatable, Sendable {
    enum Phase: Equatable, Sendable {
        case next, live, final
    }

    var phase: Phase
    /// The chip's kicker: "Next", "Live" or "Final".
    var eyebrow: String
    /// "at Seahawks", "vs Chargers". A game under way leads with its
    /// score, the team's first: "14–10 at Seahawks".
    var title: String
    /// The start and channel of a game to come, "Tomorrow 12:20 AM ·
    /// NBC"; a live game's period, "2nd Quarter · 14:14"; a result, "W
    /// 22–6". `nil` where the feed gave nothing to say.
    var detail: String?
    /// The game the chip opens.
    var game: Game
    /// The chip read as one line for VoiceOver.
    var spokenLabel: String

    /// The chip for the game at `nextGame`, or `nil` where there is none
    /// to show: an empty schedule, a game called off or postponed, or one
    /// the feed names no opponent for.
    init?(
        games: [Game],
        nextGame: Int,
        liveScores: [String: LiveGameScore] = [:],
        league: LeagueID,
        now: Date = Date(),
        calendar: Calendar = .autoupdatingCurrent
    ) {
        guard games.indices.contains(nextGame) else { return nil }
        let game = games[nextGame]
        guard !game.cancelled, !game.postponed, !game.opponent.isEmpty else { return nil }
        let liveScore = liveScores[game.gameID]
        let card = GameCardContent(game: game, league: league, liveScore: liveScore, now: now, calendar: calendar)
        let matchup = "\(card.connector) \(card.opponent)"

        let phase: Phase
        let eyebrow: String
        var title = matchup
        let detail: String?
        switch card.phase {
        case .upcoming:
            phase = .next
            eyebrow = "Next"
            detail = [card.status, card.slotLine].compactMap { $0 }.joined(separator: " · ")
        case .live:
            phase = .live
            eyebrow = "Live"
            if let liveScore {
                let score = ScoreLine.score(team: "\(liveScore.score)", opponent: "\(liveScore.opponentScore)")
                title = "\(score) \(matchup)"
            }
            detail = card.liveStage ?? GameCardContent.broadcast(of: game)
        case .final:
            phase = .final
            eyebrow = "Final"
            detail = card.resultLine
        case .cancelled, .postponed:
            return nil
        }

        self.phase = phase
        self.eyebrow = eyebrow
        self.title = title
        self.detail = detail
        self.game = game
        spokenLabel = ([eyebrow, title] + [detail].compactMap { $0 }).joined(separator: ", ")
    }
}

/// The top of a team page: its hero, over the team colour and its light
/// (`TeamPage` draws those behind it), in one template for every team
/// (T1). The crest and the team's name, which hand off to the bar's title
/// as the hero scrolls under it; the record and standing with the last
/// five results as W/D/L circles beside them; and the next game as a
/// glass chip that opens it. A season played out says so in the chip's
/// place. Drawn in the hero's ink (`View.heroPalette(_:)`, which
/// `TeamHomeLayout` sets). Plain scrolling content: it scrolls under the
/// bar with the page, never over it.
///
/// A college team in its league's poll leads the record with its rank,
/// `"#7"` (R-5). Where the line can't hold the record and the circles, the
/// circles go beneath. At regular width the crest stands beside the name
/// and the chip at the trailing edge.
struct TeamPageHeader: View {
    let team: TeamRef
    let summary: TeamHeaderSummary
    /// The next game's chip; `nil` with none to show.
    var chip: TeamHeroChipContent? = nil
    /// Opens the chip's game.
    var openGame: (@MainActor (Game) -> Void)? = nil
    /// Where the game's sheet zooms from: the chip.
    var zoomNamespace: Namespace.ID? = nil

    /// The league's poll, for a college team; empty otherwise.
    @State private var pollRanks = PollRanks.empty

    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.heroPalette) private var palette
    /// The favorites that share a name and crest, and their codes.
    @Environment(\.teamTags) private var teamTags

    /// The page around the hero (`TeamPage`), which says when the bar's
    /// title has taken over from the name here; absent in previews.
    @Environment(TeamPageChrome.self) private var chrome: TeamPageChrome?

    @ScaledMetric(relativeTo: .largeTitle) private var scaledCrestSize: CGFloat = Theme.Layout.Crest.xl

    /// The team's poll rank, or `nil` unranked.
    private var pollRank: Int? {
        pollRanks.rank(of: team.espnID)
    }

    /// Regular width lays the hero out in a row. Not at accessibility
    /// text sizes, where a row has no room for the name.
    private var usesRow: Bool {
        sizeClass == .regular && !dynamicTypeSize.isAccessibilitySize
    }

    /// The crest: larger at regular width, and at accessibility text
    /// sizes no larger than its base, so the hero leaves the page room.
    private var crestSize: CGFloat {
        if usesRow { return Theme.Layout.Crest.xxl }
        return dynamicTypeSize.isAccessibilitySize ? Theme.Layout.Crest.xl : scaledCrestSize
    }

    var body: some View {
        Group {
            if usesRow {
                rowLayout
            } else {
                stackedLayout
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Theme.Layout.screenMargin(sizeClass))
        .padding(.top, Theme.Grid.x1)
        .padding(.bottom, Theme.Grid.x3)
        .task(id: team.id) {
            pollRanks = await PollRankStore.shared.ranks(for: team.league)
        }
    }

    private var stackedLayout: some View {
        VStack(alignment: .leading, spacing: Theme.Grid.x2) {
            VStack(alignment: .leading, spacing: Theme.Grid.x1) {
                crest
                leagueEyebrow
                name
                recordRow
            }
            foot
        }
    }

    /// Which of the school's or club's teams this is, over its name, when
    /// the reader follows more than one under that name (`TeamTags`):
    /// "NCAA WOMEN'S BASKETBALL". Nothing for any other team.
    @ViewBuilder
    private var leagueEyebrow: some View {
        if teamTags[team.id] != nil {
            Text(team.league.descriptor.displayName)
                .eyebrowStyle()
                .foregroundStyle(palette.ink.opacity(0.8))
                .lineLimit(1)
                .accessibilityIdentifier("teamPage.league")
        }
    }

    private var rowLayout: some View {
        HStack(alignment: .center, spacing: Theme.Grid.x3) {
            crest
            VStack(alignment: .leading, spacing: Theme.Grid.x1) {
                leagueEyebrow
                name
                recordRow
            }
            Spacer(minLength: 0)
            foot
                .frame(maxWidth: 360)
        }
    }

    /// The crest, cut out on the hero's colour. Decorative: the name says
    /// whose it is.
    private var crest: some View {
        CutoutCrest(team: team, size: crestSize, onHex: palette.fillHex)
    }

    /// The team's name, the page's header until the hero has scrolled
    /// under the bar and the bar's own title speaks for it
    /// (`TeamPageChrome.showsBarTitle`): one header at a time, under one
    /// identifier.
    private var name: some View {
        let barSpeaks: Bool = chrome?.showsBarTitle ?? false
        return Text(team.displayName)
            .screenTitleFont()
            .lineLimit(2)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            // Past this a long name would break mid-word.
            .dynamicTypeSize(...DynamicTypeSize.accessibility1)
            .accessibilityLabel(team.displayName)
            .accessibilityAddTraits(.isHeader)
            .accessibilityIdentifier(barSpeaks ? "teamPage.heroName" : "teamPage.header")
            .accessibilityHidden(barSpeaks)
    }

    /// The record line and the form guide, side by side where they fit.
    @ViewBuilder
    private var recordRow: some View {
        if pollRank != nil || summary.recordLine != nil || !summary.form.isEmpty {
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Theme.Grid.x1) {
                    rankAndRecord
                    formGuide
                }
                VStack(alignment: .leading, spacing: Theme.Grid.x1) {
                    rankAndRecord
                    formGuide
                }
            }
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("teamPage.summary")
        }
    }

    /// `"#7 4-0 · 16th in Big 12"`: the poll rank, where there is one,
    /// before the record line.
    @ViewBuilder
    private var rankAndRecord: some View {
        let recordLine = summary.recordLine
        if pollRank != nil || recordLine != nil {
            HStack(spacing: Theme.Grid.half) {
                if let pollRank {
                    Text(PollRanks.badge(rank: pollRank) ?? "")
                        .font(Theme.Typography.rowFigureLeading)
                        .accessibilityLabel(
                            pollRanks.pollName.isEmpty
                                ? "Ranked number \(pollRank)"
                                : "Ranked number \(pollRank) in \(pollRanks.pollName)"
                        )
                }
                if let recordLine {
                    Text(recordLine)
                }
            }
            .font(Theme.Typography.rowFigure)
            .lineLimit(1)
        }
    }

    /// The last five results as circles, oldest first. The letter carries
    /// the result; the fill only echoes it (a win solid, a draw faint, a
    /// loss outlined), in the hero's ink with a win's letter cut out in
    /// the team colour, so it reads on any team colour (F4).
    @ViewBuilder
    private var formGuide: some View {
        if let label = summary.formAccessibilityLabel {
            FormDots(outcomes: summary.form, ink: palette.ink, fill: palette.fill, accessibilityLabel: label)
        }
    }

    /// The next game's chip, or that the season is over.
    @ViewBuilder
    private var foot: some View {
        if summary.seasonComplete {
            Text("Season complete")
                .eyebrowStyle()
                .heroSecondaryInk()
        } else if let chip {
            TeamHeroChip(content: chip, league: team.league, open: openGame, zoomNamespace: zoomNamespace)
        }
    }
}

/// The chip at the foot of a team page's hero: the kicker ("Next", "Live"),
/// the opponent's crest, the matchup over its start and channel, on the
/// hero chips' glass. A button that opens the game. At accessibility text
/// sizes the crest gives its room to the words, which stack under the
/// kicker and wrap rather than cut off.
private struct TeamHeroChip: View {
    let content: TeamHeroChipContent
    let league: LeagueID
    let open: (@MainActor (Game) -> Void)?
    let zoomNamespace: Namespace.ID?

    @Environment(\.heroPalette) private var palette
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @ScaledMetric(relativeTo: .headline) private var crestSize: CGFloat = Theme.Layout.Crest.m
    @ScaledMetric(relativeTo: .headline) private var minHeight: CGFloat = Theme.Layout.Row.double

    private var stacks: Bool { dynamicTypeSize.isAccessibilitySize }

    var body: some View {
        Button {
            open?(content.game)
        } label: {
            label
        }
        .buttonStyle(.plain)
        .heroChipSurface()
        .modifier(OptionalZoomSource(id: content.game.id, namespace: zoomNamespace))
        .accessibilityLabel(content.spokenLabel)
        .accessibilityHint("Opens the game.")
        .accessibilityIdentifier("team.hero.chip")
    }

    private var label: some View {
        HStack(spacing: Theme.Grid.x1) {
            if stacks {
                VStack(alignment: .leading, spacing: Theme.Grid.half) {
                    kicker
                    lines
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                kicker
                HomeOpponentCrest(game: content.game, league: league, size: crestSize, onHex: palette.chipTintHex)
                lines
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            Image(systemName: "chevron.forward")
                .font(.footnote.weight(.semibold))
                .accessibilityHidden(true)
        }
        .foregroundStyle(palette.chipInk)
        .padding(.horizontal, Theme.Layout.cardPadding)
        .padding(.vertical, Theme.Grid.x1)
        .frame(minHeight: minHeight)
        .contentShape(Theme.Radius.innerShape)
    }

    /// "NEXT", or "LIVE" after its dot: in the chip's ink, where a red dot
    /// would vanish on a red team's chip. The word says it too.
    private var kicker: some View {
        HStack(spacing: Theme.Grid.half) {
            if content.phase == .live {
                LiveDot(color: palette.chipInk)
            }
            Text(content.eyebrow)
        }
        .eyebrowStyle()
        .lineLimit(1)
        .fixedSize()
    }

    /// The matchup over its detail: a line each in the chip's row, as
    /// many as they need once stacked.
    private var lines: some View {
        VStack(alignment: .leading, spacing: Theme.Grid.textPair) {
            Text(content.title)
                .font(Theme.Typography.headline)
                .lineLimit(stacks ? nil : 1)
            if let detail = content.detail, !detail.isEmpty {
                Text(detail)
                    .font(Theme.Typography.metadata)
                    .lineLimit(stacks ? nil : 1)
            }
        }
        .multilineTextAlignment(.leading)
        .fixedSize(horizontal: false, vertical: true)
    }
}

/// `zoomSource(id:in:)` where there is a namespace to zoom in.
private struct OptionalZoomSource: ViewModifier {
    let id: String
    let namespace: Namespace.ID?

    @ViewBuilder
    func body(content: Content) -> some View {
        if let namespace {
            content.zoomSource(id: id, in: namespace)
        } else {
            content
        }
    }
}

/// One result in a form guide: its letter in a small capsule.
///
/// Given the colour it sits on (`ink` and `fill`), a win is a solid ink
/// pill with its letter cut out in the fill, a loss an ink outline and a
/// draw a faint ink wash, so the three read apart at a glance and the win's
/// letter clears 4.5:1 (the translucent capsules measured 3.3:1 on red).
/// Without them it keeps the older translucent look, in the inherited
/// foreground style.
struct FormCapsule: View {
    let outcome: Record.Outcome
    /// The header's text colour, which the pill is drawn in.
    var ink: Color?
    /// The colour behind the pill, which a win's letter is drawn in.
    var fill: Color?

    init(outcome: Record.Outcome, ink: Color? = nil, fill: Color? = nil) {
        self.outcome = outcome
        self.ink = ink
        self.fill = fill
    }

    var body: some View {
        if let ink, let fill {
            solid(ink: ink, fill: fill)
        } else {
            translucent
        }
    }

    /// A fixed circle a little over the letter's height, so a row of them
    /// lines up; it grows with Dynamic Type.
    @ScaledMetric(relativeTo: .caption2) private var diameter: CGFloat = 20

    private func solid(ink: Color, fill: Color) -> some View {
        Text(outcome.letter)
            .font(Theme.Typography.pill)
            .foregroundStyle(outcome == .win ? fill : ink)
            .frame(minWidth: diameter, minHeight: diameter)
            .background {
                switch outcome {
                case .win:
                    Capsule().fill(ink)
                case .draw:
                    Capsule().fill(ink.opacity(0.22))
                case .loss:
                    Capsule().strokeBorder(ink, lineWidth: 1.25)
                }
            }
    }

    private var translucent: some View {
        Text(outcome.letter)
            .font(Theme.Typography.pill)
            .padding(.horizontal, Theme.Grid.half)
            .padding(.vertical, Theme.Grid.textPair)
            // An unstyled shape takes the foreground style: the header's ink.
            .background {
                switch outcome {
                case .win:
                    Capsule().opacity(0.3)
                case .draw:
                    Capsule().opacity(0.12)
                case .loss:
                    Capsule().strokeBorder(lineWidth: 1).opacity(0.5)
                }
            }
    }
}

/// A team page's hero as it collapses: faded out as it scrolls under the
/// bar, where the bar's own title takes over (`TeamPageChrome`). Its own
/// view, so only the hero is drawn again as the page scrolls.
private struct HeroCollapseFade<Content: View>: View {
    let content: Content

    @Environment(TeamPageChrome.self) private var chrome: TeamPageChrome?

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        let opacity: CGFloat = chrome?.heroContentOpacity ?? 1
        content
            .opacity(Double(opacity))
    }
}

/// The body of every team page: its hero over the team colour, then the
/// sections on a page lit by that colour, which rounds its top corners
/// where it rises over the hero in light mode (`ambientPage(fillHex:)`).
/// Each section is a header on the page over its content. No glass: this
/// is scrolling content (B1).
///
/// Lays the page out only. The page scrolls in `TeamPage`'s scroll view,
/// which draws the team colour and its light behind the hero, hands the
/// hero's colours down (`EnvironmentValues.heroPalette`), and carries the
/// bar the hero's name hands off to. The hero and the page scroll
/// together, one after the other, so neither is ever drawn over the other.
struct TeamHomeLayout<Header: View, Content: View>: View {
    let content: Content
    let header: Header

    init(@ViewBuilder content: () -> Content, @ViewBuilder header: () -> Header) {
        self.content = content()
        self.header = header()
    }

    @Environment(\.containerSize) private var containerSize
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.heroPalette) private var palette
    @Environment(TeamPageChrome.self) private var chrome: TeamPageChrome?

    /// The widest the page's column runs at regular width (an iPad), where
    /// its sections stand in two columns (T10); each table in them is
    /// capped narrower still.
    static var regularWidth: CGFloat { 1100 }

    /// The column's cap: two columns' worth at regular width, a readable
    /// line's on an iPhone (where it changes nothing).
    private var columnWidth: CGFloat {
        sizeClass == .regular ? Self.regularWidth : Theme.readableWidth
    }

    var body: some View {
        let margin: CGFloat = Theme.Layout.screenMargin(sizeClass)
        VStack(spacing: 0) {
            HeroCollapseFade {
                header
                    .heroPalette(palette)
            }
            // In line with the page's column; the team colour behind
            // it is `TeamPage`'s, full-bleed.
            .readableContentWidth(columnWidth)
            .onGeometryChange(for: CGFloat.self) { proxy in
                proxy.size.height
            } action: { height in
                chrome?.headerHeight = height
            }

            VStack(spacing: Theme.Layout.sectionGap) {
                content
            }
            .environment(\.teamPageRailMargin, margin)
            .padding(.horizontal, margin)
            .padding(.top, Theme.Grid.x2)
            .padding(.bottom, Theme.Layout.tabBarClearance)
            // A column on an iPad, centred on the page, which stays
            // full-bleed (B-14); the full width on an iPhone.
            .readableContentWidth(columnWidth)
            // At least a screen tall, so a page still loading covers the hero
            // rather than leaving it showing beneath a short page.
            .frame(maxWidth: .infinity, minHeight: containerSize.height, alignment: .top)
            .ambientPage(fillHex: palette.teamFillHex)
        }
    }
}

/// The one way a section header offers more (F6), in its earlier call
/// shape: drawn as `HeaderLink` draws it, a text button and a chevron in
/// the link colour, at least 44 pt tall. Icons stay for what filters or
/// sorts a section in place.
struct SeeAllLink: View {
    var title: String = "See All"
    let identifier: String
    let action: () -> Void

    var body: some View {
        HeaderLink(title, identifier: identifier) {
            action()
        }
    }
}
