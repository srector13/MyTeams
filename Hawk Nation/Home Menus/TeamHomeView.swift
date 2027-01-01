//
//  TeamHomeView.swift
//  myTeams
//
//  Created by Stephen Rector on 9/27/26.
//  Copyright © 2026 Stephen Rector. All rights reserved.
//

import SwiftUI

/// One team's page: its hero, then its roster, schedule, league
/// standings, stat leaders and news.
///
/// Everything that differs between teams comes from the `TeamRef` and its
/// league's `LeagueDescriptor`. The only branch is on the league's sport,
/// which decides the roster feed's shape and so the player type the page is
/// built around.
struct TeamHomeView: View {
    let team: TeamRef
    /// Keeps the page's model while the page is not mounted.
    let pages: TeamPages

    var body: some View {
        switch team.league.descriptor.kind {
        case .basketball: TeamHomeContent(team: team, model: pages.model(for: team, loadRoster: downloadBasketballRoster(team:)))
        case .football: TeamHomeContent(team: team, model: pages.model(for: team, loadRoster: downloadFootballRoster(team:)))
        case .baseball: TeamHomeContent(team: team, model: pages.model(for: team, loadRoster: downloadBaseballRoster(team:)))
        case .soccer: TeamHomeContent(team: team, model: pages.model(for: team, loadRoster: downloadSoccerRoster(team:)))
        case .hockey: TeamHomeContent(team: team, model: pages.model(for: team, loadRoster: downloadHockeyRoster(team:)))
        // No roster or player sheets for a sport the app doesn't know yet:
        // the page keeps its schedule, standings, leaders and news.
        case .other: TeamHomeContent(team: team, model: pages.model(for: team, loadRoster: { _ in .success([SoccerPlayer]()) }))
        }
    }
}

/// The team pages' state that outlives the pages themselves.
///
/// `Home` mounts only the selected team's page. Each team's model is kept
/// here, so a page that comes back shows what it had loaded at once and
/// fetches only its schedule again, plus any feed past its time-to-live
/// (`TeamModel.refreshExpiredFeeds`, A-3); so are its scroll offset, which
/// the page restores, and its hero's height, from which the page knows at
/// its first frame how far that offset has collapsed the hero.
/// Deliberately not observable: nothing redraws when an entry is added or
/// a scroll offset is recorded.
@MainActor
final class TeamPages {
    private var models: [TeamRef.ID: AnyObject] = [:]
    private var scrollOffsets: [TeamRef.ID: CGFloat] = [:]
    private var heroHeights: [TeamRef.ID: CGFloat] = [:]

    /// The team's model, made on first use.
    func model<Player: RosterPlayer>(
        for team: TeamRef,
        loadRoster: @escaping @Sendable (TeamRef) async -> Result<[Player], NetworkError>
    ) -> TeamModel<Player> {
        if let model = models[team.id] as? TeamModel<Player> {
            return model
        }
        let model = TeamModel(team: team, newsURL: team.newsURL, loadRoster: loadRoster)
        models[team.id] = model
        return model
    }

    /// How far down the reader left the team's page, in points.
    func scrollOffset(for teamID: TeamRef.ID) -> CGFloat {
        scrollOffsets[teamID] ?? 0
    }

    func setScrollOffset(_ offset: CGFloat, for teamID: TeamRef.ID) {
        scrollOffsets[teamID] = offset
    }

    /// How tall the team's hero was when its page last measured it, in
    /// points; 0 before it has.
    func heroHeight(for teamID: TeamRef.ID) -> CGFloat {
        heroHeights[teamID] ?? 0
    }

    func setHeroHeight(_ height: CGFloat, for teamID: TeamRef.ID) {
        heroHeights[teamID] = height
    }

    /// Forgets every team but `teamIDs`, such as one just unfollowed.
    func retain(_ teamIDs: [TeamRef.ID]) {
        let kept = Set(teamIDs)
        models = models.filter { kept.contains($0.key) }
        scrollOffsets = scrollOffsets.filter { kept.contains($0.key) }
        heroHeights = heroHeights.filter { kept.contains($0.key) }
    }
}

/// A team page for one sport's player type.
private struct TeamHomeContent<Player: PlayerSheetDescribing>: View {
    let team: TeamRef
    /// Owned by `TeamPages`, so it outlives this view.
    let model: TeamModel<Player>

    /// The page around this content (`TeamPage`); absent in previews.
    @Environment(TeamPageChrome.self) private var chrome: TeamPageChrome?

    /// Where a player sheet asked for with this team's page waits
    /// (`TeamNavigator.pendingPlayer`); absent in previews.
    @Environment(TeamNavigator.self) private var navigator: TeamNavigator?

    /// The player whose sheet was asked for with the page, such as a leader
    /// tapped on a leaderboard (t_8d15e070). A roster card's own sheet is
    /// `RosterSection`'s.
    @State private var requestedPlayer: Player?

    /// Whether the page is on screen: not under a page pushed over it, nor
    /// a "More" tab's page waiting off screen. Only a page on screen opens
    /// a requested sheet.
    @State private var isOnScreen = false

    /// Regular width (an iPad) lays the sections out in two columns under
    /// the roster (T10).
    @Environment(\.horizontalSizeClass) private var sizeClass

    /// The game the hero's chip opened.
    @State private var heroGame: Game?

    /// Where that game's sheet zooms from: the chip (X-13).
    @Namespace private var heroZoom

    /// Opens the player sheet asked for with this page, once the page is on
    /// screen and its roster lists the player; forgets one the roster
    /// turns out not to list.
    private func presentRequestedPlayer() {
        guard isOnScreen, let navigator else { return }
        let roster = model.allPlayers
        guard let id = navigator.takePlayer(
            for: team.id,
            rosterIDs: roster.map { String(describing: $0.id) },
            rosterState: model.rosterState
        ) else { return }
        requestedPlayer = roster.first { String(describing: $0.id) == id }
    }

    var body: some View {
        TeamHomeLayout {
            // Who plays for the team first, a rail one card tall, so a
            // long roster pushes nothing down; then what's on and where
            // the team stands.
            roster

            if sizeClass == .regular {
                // Two columns under the full-width roster (T10): what's on
                // and where the team stands, then its leaders and stories.
                // A rail in a column stops at the column's edge.
                HStack(alignment: .top, spacing: Theme.Grid.x3) {
                    VStack(spacing: Theme.Layout.sectionGap) {
                        schedule
                        StandingsSection(model: model, team: team)
                    }
                    .frame(maxWidth: .infinity)

                    VStack(spacing: Theme.Layout.sectionGap) {
                        LeadersSection(model: model, team: team)
                        NewsSection(model: model, teamColor: team.color)
                    }
                    .frame(maxWidth: .infinity)
                }
                .environment(\.teamPageRailMargin, 0)
            } else {
                schedule

                StandingsSection(model: model, team: team)

                // The team's stat leaders, and the way into the league's.
                LeadersSection(model: model, team: team)

                NewsSection(model: model, teamColor: team.color)
            }
        } header: {
            TeamPageHeader(
                team: team,
                summary: TeamHeaderSummary(
                    team: team,
                    games: model.games,
                    nextGame: model.nextGame,
                    record: model.displayRecord(),
                    standings: model.standings,
                    scheduleLoaded: model.scheduleState == .loaded
                ),
                chip: TeamHeroChipContent(
                    games: model.games,
                    nextGame: model.nextGame,
                    liveScores: model.liveScores,
                    league: team.league
                ),
                openGame: { game in heroGame = game },
                zoomNamespace: heroZoom
            )
        }
        .sheet(item: $heroGame) { game in
            GameDetailView(game: game, team: team)
                .teamLinksCloseSheet()
                .zoomTransition(sourceID: game.id, in: heroZoom)
        }
        // `Home` mounts only the selected team's page, so this runs — and
        // polls — only while the team is selected: a new selection is a new
        // page, and the old page's task is cancelled with it. Each mount
        // also refetches whichever feed has gone stale (A-3); a forced
        // refresh of every feed is `model.refreshAll()` (C-1).
        .task(id: team.id) { await model.load() }
        // Pulling the page down refreshes every feed (C-1): the page's
        // scroll view is `TeamPage`'s, so it calls back through the chrome.
        .onAppear {
            chrome?.refresh = { [model] in await model.refreshAll() }
            isOnScreen = true
            presentRequestedPlayer()
        }
        .onDisappear { isOnScreen = false }
        // A player asked for while the page is on screen, or whose roster
        // has just loaded.
        .onChange(of: navigator?.pendingPlayer) { presentRequestedPlayer() }
        .onChange(of: model.rosterState) { presentRequestedPlayer() }
        .onChange(of: model.allPlayers.count) { presentRequestedPlayer() }
        // As soon as the roster lands, ask Wikidata about all of it in one
        // query (`WikidataHeadshotStore.prefetch`), so a card whose ESPN
        // headshot is missing finds its Commons photo already known.
        .onChange(of: model.allPlayers, initial: true) {
            WikidataHeadshotStore.shared.prefetch(
                espnIDs: model.allPlayers.map(\.playerID),
                league: team.league
            )
            // Tier 3, soccer only, with the reader's own key: joins the
            // roster to API-Football by name and team, and starts the
            // club's weekly sweep if it is due. Nothing without a key.
            ApiFootballHeadshotStore.shared.prefetch(
                roster: model.allPlayers.map { ApiFootballRosterEntry(espnID: $0.playerID, name: $0.name) },
                team: team.displayName,
                league: team.league
            )
        }
        .sheet(item: $requestedPlayer) { player in
            PlayerDetailView(player: player, team: team)
                .teamLinksCloseSheet()
        }
    }
}

extension TeamHomeContent {
    /// The roster's rail, or the note for a sport without rosters.
    @ViewBuilder
    var roster: some View {
        if team.league.descriptor.kind == .other {
            VStack(alignment: .leading, spacing: Theme.Layout.headerToContent) {
                PageSectionHeader("Roster")
                SectionStatusView(
                    message: "Not Supported Yet",
                    detail: "Rosters for this sport aren't supported yet."
                )
                .contentCard()
            }
        } else {
            RosterSection(model: model) { player in
                PlayerCard(player: player, state: model.sort, league: team.league, team: team)
            } detail: { player in
                PlayerDetailView(player: player, team: team)
                    .teamLinksCloseSheet()
            } filterMenu: {
                RosterFilterMenu(model: model, entries: team.league.descriptor.rosterFilters)
            }
        }
    }

    /// The schedule's rail, its cards straight on the page. The league's
    /// `RecordRule` decides how abandoned and unflagged fixtures count in
    /// the record.
    var schedule: some View {
        ScheduleSection(model: model) { game in
            GameView(
                game: game,
                team: team,
                liveScore: model.liveScores[game.gameID],
                surface: .page
            )
        } detail: { game in
            GameDetailView(game: game, team: team)
                .teamLinksCloseSheet()
        }
    }
}

/// The roster's filter menu: "All", then the league's filters.
private struct RosterFilterMenu<Player: RosterPlayer>: View {
    let model: TeamModel<Player>
    let entries: [RosterFilterEntry]

    var body: some View {
        Button("All") { model.filter() }

        ForEach(entries, id: \.self) { entry in
            switch entry {
            case .filter(let filter):
                button(filter)
            case .menu(let title, let filters):
                Menu(title) {
                    ForEach(filters, id: \.self) { filter in
                        button(filter)
                    }
                }
            }
        }
    }

    private func button(_ filter: RosterFilter) -> some View {
        Button(filter.label) {
            let unit = filter.unit
            let position = filter.position
            model.filter { player in
                (unit == nil || player.unit == unit)
                    && (position == nil || player.position == position)
            }
        }
    }
}

#Preview {
    TeamHomeView(team: TeamCatalog.seeded(league: .nfl, espnID: "12")!, pages: TeamPages())
}
