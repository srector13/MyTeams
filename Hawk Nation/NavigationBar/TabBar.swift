//
//  TabBar.swift
//  myTeams
//
//  Created by Stephen Rector on 10/22/20.
//  Copyright © 2020 Stephen Rector. All rights reserved.
//

import SwiftUI
import UIKit

// The teams on this screen are the reader's favorites (`FavoritesStore`),
// resolved through `RemoteTeamCatalog` and shown in favorites order.

/// The app's root screen: the system tab bar, Home first — every
/// favorite's live games, the week's upcoming games and results, and
/// headlines together (`HomeView`, t_0b94af11) — then one tab per favorite
/// team, each showing that team's scrolling page, and Search, which finds
/// any team and opens its page (`TeamBrowserView.SearchTab`): a tab at
/// regular width, and at compact width a button in Home's bar, so the
/// bar's five slots go to Home and four teams (`HomeTabs.searchIsTab`).
/// The app opens on Home. Teams are added from Settings (t_fa6748f4), from
/// Home's empty state, or by following one found in Search.
///
/// A standard `TabView`, so the platform draws the bar: its Liquid Glass,
/// selection indicator and animation, the large content viewer, minimizing
/// on scroll, and the "More" tab that takes the favorites past what the bar
/// holds.
struct Home: View {
    /// A team to switch to, set when a widget link opens the app. Cleared
    /// once handled; a team that is not a favorite opens over a favorite's
    /// page (`HomeRouting.linkedTeamResolved`).
    @Binding var deepLinkedTeamID: TeamRef.ID?

    /// A game a link asked for, with `deepLinkedTeamID` its team: its
    /// sheet opens over the team's page (R-3). Cleared with the team link.
    @Binding var deepLinkedGame: WidgetDeepLink.GameTarget?

    /// A game link whose team is selected, until its game is found in the
    /// team's schedule (`HomeRouting.State.openGame`).
    @State private var openGame: WidgetDeepLink.GameTarget?

    /// The linked game's sheet.
    @State private var linkedGame: LinkedGame?

    /// A linked team that is not a favorite, until it resolves and its page
    /// opens (`HomeRouting.State.pendingVisit`).
    @State private var pendingVisit: TeamRef.ID?

    /// The favorites as teams. Starts with those the bundled catalog knows,
    /// so the first frame has any bundled teams followed, then fills in from
    /// the catalog.
    @State private var teams: [TeamRef] = FavoritesStore.shared.teamIDs.compactMap(TeamCatalog.team(id:))

    /// Home at every launch (`HomeTabs.homeID`): there is no memory of the
    /// last tab. A widget link still opens its team's tab.
    @State private var selection: TeamRef.ID = HomeTabs.homeID

    @State private var showsBrowser = false

    /// Settings, opened from a team page's gear. Here rather than on the
    /// page, which is mounted only while its team is selected: removing
    /// that team in Settings → Manage Teams, or a widget link arriving,
    /// moves the selection and unmounts the page, and Settings with it
    /// (A-5).
    @State private var showsSettings = false

    /// Search, opened from Home's bar at compact width, where it has no tab
    /// (`HomeTabs.searchIsTab`): the browser over the tab view, full screen.
    @State private var showsSearch = false

    /// Settings opened from a team's page inside Search's cover. Its own,
    /// since `showsSettings`' sheet is under the cover.
    @State private var showsSearchSettings = false

    /// Each team's model and scroll offset, kept while its page is not
    /// mounted.
    @State private var pages = TeamPages()

    /// Other teams' pages opened over each favorite's page, by tab
    /// (`HomeRouting.teamOpened`).
    @State private var visits: [TeamRef.ID: [TeamVisit]] = [:]

    /// How a page asks for another team's page, or for a player's sheet
    /// on one (t_8d15e070).
    @State private var navigator = TeamNavigator()

    /// The search tab's stack: the browser's sports and leagues, and the
    /// teams' pages opened from them. Here rather than in the browser, so a
    /// page on it asking for another team's page pushes that page on the
    /// same stack (`HomeRouting.searchPath`).
    @State private var searchPath: [TeamBrowserView.Route] = []

    /// Bumped when a favorite's crest lands in `LogoStore`, so the tab items
    /// read it again (`TabCrest`).
    @State private var crestRevision = 0

    @Bindable private var store = FavoritesStore.shared

    /// VoiceOver and Switch Control keep the bar at full size: a minimized
    /// bar hides the other teams' tabs from them.
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.accessibilitySwitchControlEnabled) private var switchControl

    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.displayScale) private var displayScale

    /// The reader's theme, whose accent tints the selected tab unless it is
    /// a grey that would make the selected tab the dimmest (A4).
    @Environment(\.brandTheme) private var brandTheme

    // Spelled out: the private state makes the memberwise init private.
    init(deepLinkedTeamID: Binding<TeamRef.ID?>, deepLinkedGame: Binding<WidgetDeepLink.GameTarget?> = .constant(nil)) {
        self._deepLinkedTeamID = deepLinkedTeamID
        self._deepLinkedGame = deepLinkedGame
    }

    private var routing: HomeRouting.State {
        HomeRouting.State(
            selection: selection,
            pendingLink: deepLinkedTeamID,
            showsSettings: showsSettings,
            visits: visits,
            pendingGame: deepLinkedGame,
            openGame: openGame,
            pendingVisit: pendingVisit
        )
    }

    private func apply(_ routed: HomeRouting.State) {
        if selection != routed.selection {
            selection = routed.selection
        }
        if deepLinkedTeamID != routed.pendingLink {
            deepLinkedTeamID = routed.pendingLink
        }
        if showsSettings != routed.showsSettings {
            showsSettings = routed.showsSettings
        }
        if visits != routed.visits {
            visits = routed.visits
        }
        if deepLinkedGame != routed.pendingGame {
            deepLinkedGame = routed.pendingGame
        }
        if openGame != routed.openGame {
            openGame = routed.openGame
        }
        if pendingVisit != routed.pendingVisit {
            pendingVisit = routed.pendingVisit
        }
    }

    /// Finds the linked game in its team's schedule and opens its sheet,
    /// then forgets the link. A game the schedule does not list opens
    /// nothing; the team's page is already on screen.
    private func presentOpenGame() async {
        guard let target = openGame else { return }
        // Unless a newer link has replaced it meanwhile.
        defer { if openGame == target { openGame = nil } }
        // A favorite's, or a linked team's opened over one.
        let visited = visits.values.flatMap { $0.map(\.team) }
        guard let team = teams.first(where: { $0.id == target.teamID }) ?? visited.first(where: { $0.id == target.teamID }),
              case .success(let games) = await downloadScheduleData(team: team),
              !Task.isCancelled,
              let game = games.first(where: { $0.gameID == target.eventID })
        else { return }
        linkedGame = LinkedGame(game: game, team: team)
    }

    /// The other teams' pages pushed over `teamID`'s page.
    private func visitPath(for teamID: TeamRef.ID) -> Binding<[TeamVisit]> {
        Binding {
            visits[teamID] ?? []
        } set: { path in
            LinkTrace.add("stack of \(teamID) wrote path=\(path.map(\.team.id))")
            visits[teamID] = path.isEmpty ? nil : path
        }
    }

    /// The teams whose pages are open as visits, over a favorite's page or
    /// on the search tab's stack, whose models `pages` keeps alongside the
    /// favorites'.
    private var visitedIDs: [TeamRef.ID] {
        let overFavorites = visits.values.flatMap { $0.map(\.team.id) }
        let onSearch = searchPath.compactMap { $0.pushedTeam?.id }
        return overFavorites + onSearch
    }

    /// The tab view's selection: a tap on a team's tab chooses that team,
    /// as a pick from the "More" list does (`teamPage`).
    private var tabSelection: Binding<TeamRef.ID> {
        Binding {
            selection
        } set: { tab in
            choose(tab)
        }
    }

    /// What a tap on a team's crest does: its page, through `navigator`.
    private var teamLink: @MainActor (TeamRef) -> Void {
        let opener = navigator
        return { team in
            opener.open(resolving: team)
        }
    }

    /// The page pushed over Home's or a favorite's for a team that isn't
    /// followed (`TeamVisit`).
    private func visitPage(_ visit: TeamVisit) -> AnyView {
        AnyView(TeamPageBody(
            team: visit.team,
            pages: pages,
            isVisit: true,
            showSettings: { showsSettings = true }
        ))
    }

    /// The reader chose `team`, from its tab in the bar or from "More".
    private func choose(_ team: TeamRef.ID) {
        apply(HomeRouting.teamChosen(routing, team: team, teams: teams.map(\.id)))
    }

    /// Restarts the crest prefetch when the favorites or the colour scheme
    /// (and with it the crest variant) change.
    private var crestTaskID: String {
        teams.map(\.id).joined(separator: ",") + (colorScheme == .dark ? "|dark" : "|light")
    }

    var body: some View {
        GeometryReader { proxy in
            Group {
                if teams.isEmpty && !store.teamIDs.isEmpty {
                    // Favorites still resolving at launch: not the empty
                    // state, which would flash "Add Teams" at a reader who
                    // follows teams.
                    Theme.Surface.content
                        .ignoresSafeArea()
                } else if !HomeTabs.showsTabBar(teamCount: teams.count) {
                    // With no favorites — a fresh install, or every team
                    // unfollowed — Home's empty state alone, with no bar
                    // holding nothing but Home (H9): its "Add your first
                    // team" is the way in rather than a sheet at launch
                    // (t_afe5c297). The bar arrives with the first team.
                    HomeView(
                        teams: teams,
                        addTeams: { showsBrowser = true },
                        showSettings: { showsSettings = true },
                        visits: visitPath(for: HomeTabs.homeID),
                        visitPage: visitPage
                    )
                } else {
                    tabs
                }
            }
            .environment(\.containerSize, proxy.size)
        }
        .environment(navigator)
        // Every crest is a link to its team's page (`TeamLogo`).
        .environment(\.openTeamLink, teamLink)
        // Two favorites under one name and crest are told apart by a code
        // (`TeamTags`).
        .environment(\.teamTags, TeamTags.tags(for: teams))
        .task(id: store.teamIDs) {
            pages.retain(store.teamIDs + visitedIDs)
            teams = await store.teamRefs()
            apply(HomeRouting.favoritesResolved(routing, teams: teams.map(\.id)))
        }
        // A page asked for a team's page: a favorite's tab, or the team's
        // page pushed over the one on screen (t_8d15e070). On the search
        // tab, any team's page is pushed on its stack, the reader still
        // browsing there.
        .onChange(of: navigator.request) { _, _ in
            guard let team = navigator.takeRequest() else {
                LinkTrace.add("home request changed, none to take")
                return
            }
            LinkTrace.add("home request \(team.id) selection=\(selection) search=\(showsSearch) teams=\(teams.map(\.id))")
            if showsSearch || selection == HomeTabs.searchID {
                searchPath = HomeRouting.searchPath(searchPath, opening: team)
            } else {
                apply(HomeRouting.teamOpened(routing, team: team, teams: teams.map(\.id)))
            }
            LinkTrace.add("home applied visits=\(visits.mapValues { $0.map(\.team.id) })")
        }
        .onChange(of: deepLinkedTeamID, initial: true) { _, link in
            // A link's page opens under Search's cover, so the cover goes.
            if link != nil {
                showsSearch = false
            }
            apply(HomeRouting.linkChanged(routing, teams: teams.map(\.id), favoriteIDs: store.teamIDs))
        }
        // A linked team that is not a favorite: its page, over a
        // favorite's, once the team resolves.
        .task(id: pendingVisit) {
            guard let id = pendingVisit else { return }
            let team = await WidgetTeams.resolve(id, within: .seconds(10))
            guard !Task.isCancelled else { return }
            apply(HomeRouting.linkedTeamResolved(routing, id: id, team: team, teams: teams.map(\.id)))
        }
        // The widgets read the favorites from the store the app shares
        // through, as teams (`SharedFavoritesMirror`); again as late
        // lookups resolve.
        .task(id: store.resolutionKey) {
            store.shareWithWidgets(await store.teamRefs())
        }
        // A game link's team is selected: its sheet, once the schedule
        // names the game (R-3).
        .task(id: openGame) {
            await presentOpenGame()
        }
        .sheet(item: $linkedGame) { linked in
            GameDetailView(game: linked.game, team: linked.team)
                .teamLinksCloseSheet()
                .environment(\.openTeamLink, teamLink)
        }
        // A tab item takes a finished image, not a view that loads one, so
        // the crests are fetched here and the items redrawn as each lands.
        .task(id: crestTaskID) {
            let dark = colorScheme == .dark
            for team in teams {
                if await TabCrest.prefetch(team, dark: dark) {
                    crestRevision += 1
                }
            }
        }
        // In the pickers and Settings a crest is part of its row.
        .sheet(isPresented: $showsBrowser) {
            TeamBrowserView(title: "Add Teams")
                .withoutTeamLinks()
        }
        // Outlives any one team's page (A-5).
        .sheet(isPresented: $showsSettings) {
            SettingsView()
                .withoutTeamLinks()
        }
        .fullScreenCover(isPresented: $showsSearch) {
            searchCover
        }
        // Search moves between the bar and Home's button with the width
        // (an iPad's window resized): it stays open across the move.
        .onChange(of: searchIsTab) { _, isTab in
            let placed = HomeRouting.searchPlaced(selection: selection, showsCover: showsSearch, isTab: isTab)
            if selection != placed.selection {
                selection = placed.selection
            }
            if showsSearch != placed.showsCover {
                showsSearch = placed.showsCover
            }
        }
        // A key saved, or the toggle turned on, in that sheet: the team
        // page under it has its roster already and asks nothing more, so
        // the API-Football store sweeps what it has seen (t_1fa9b665).
        .onChange(of: ApiFootballSettings.shared.isActive) { _, isActive in
            if isActive { ApiFootballHeadshotStore.shared.resume() }
        }
    }

    /// Home's tab, then the favorites' tabs: those past the bar's room
    /// under the system's "More" (`HomeTabs.barCount`). Teams are added
    /// from Settings (t_fa6748f4).
    ///
    /// Search is a tab at regular width only (`HomeTabs.searchIsTab`). At
    /// compact width the system counts a search-role tab among the bar's
    /// five, which sent a fourth team under "More", so there Search is a
    /// button in Home's bar and the five slots are Home's and four teams'.
    ///
    /// The search tab is declared after the teams the bar shows and before
    /// those under "More": iOS 26 draws a search-role tab apart, at the
    /// bar's trailing end, wherever it is declared.
    @ViewBuilder
    private var tabs: some View {
        let _ = crestRevision
        let barCount = HomeTabs.barCount(
            teamCount: teams.count,
            // Home always holds one of the bar's slots.
            barCapacity: sizeClass == .compact
                ? HomeTabs.compactCapacity - HomeTabs.fixedTabCount(searchIsTab: searchIsTab)
                : nil
        )
        TabView(selection: tabSelection) {
            homeTab

            ForEach(Array(teams.prefix(barCount))) { team in
                teamTab(team, inMore: false)
            }

            if searchIsTab {
                searchTab
            }

            ForEach(Array(teams.dropFirst(barCount))) { team in
                teamTab(team, inMore: true)
            }
        }
        // The selected tab in full-strength label ink where the theme's
        // accent is a grey dimmer than the other tabs' labels (A4), and at
        // regular width, where the bar floats over each page's hero and an
        // accent on a team colour's glass can't be relied on to read. Each
        // tab's page puts the theme's tint back (`TabPageChrome`).
        .tint(
            HomeTabs.selectedTabUsesLabelInk(brandTheme, floatsOverHero: sizeClass == .regular)
                ? Color.primary
                : brandTheme.accentColor
        )
        // The bar shrinks to the selected tab as the page scrolls down and
        // comes back on scrolling up or a tap, as the system's apps do.
        .tabBarMinimizeBehavior(voiceOver || switchControl ? .never : .onScrollDown)
        .modifier(HomeSidebar(isRegularWidth: sizeClass == .regular))
        // A tick as the team changes (C-4).
        .sensoryFeedback(.selection, trigger: selection)
        // The alerts presenter skips the banner for the team on screen
        // (C-8); Home is every team's, and Search no favorite's, so no
        // banner is skipped there.
        .onChange(of: selection, initial: true) { _, tab in
            ScoreAlertForeground.shared.teamID = HomeTabs.alertTeamID(forTab: tab)
        }
    }

    /// Search: any team, followed or not, found by name or browsed by
    /// sport, and its full page pushed on the tab's stack — the page a
    /// favorite's tab shows, with the follow button in its bar
    /// (`TeamBrowserView.SearchTab`). iOS 26's search role: on iPhone the
    /// round search button at the bar's trailing end, on iPad in the tab
    /// bar and sidebar.
    private var searchTab: some TabContent<TeamRef.ID> {
        Tab("Search", systemImage: "magnifyingglass", value: HomeTabs.searchID, role: .search) {
            searchBrowser(
                isOnScreen: selection == HomeTabs.searchID,
                close: nil,
                showSettings: { showsSettings = true }
            )
            .modifier(TabPageChrome(theme: brandTheme))
        }
        .accessibilityIdentifier("search.tab")
    }

    /// Whether Search is a tab in the bar, rather than a button in Home's
    /// bar (`HomeTabs.searchIsTab`).
    private var searchIsTab: Bool {
        HomeTabs.searchIsTab(isCompactWidth: sizeClass == .compact)
    }

    /// Search over the tab view, at compact width: the same browser and
    /// stack as the tab's, with a close button on its first page. The
    /// cover is outside the tab view, so it is handed what the tabs' pages
    /// read from it.
    private var searchCover: some View {
        GeometryReader { proxy in
            searchBrowser(
                isOnScreen: true,
                close: { showsSearch = false },
                showSettings: { showsSearchSettings = true }
            )
            .environment(\.containerSize, proxy.size)
        }
        .environment(navigator)
        .environment(\.openTeamLink, teamLink)
        .tint(brandTheme.accentColor)
        .sheet(isPresented: $showsSearchSettings) {
            SettingsView()
                .withoutTeamLinks()
        }
    }

    /// The search browser on `searchPath`, as the tab's root or the
    /// cover's (`close`).
    private func searchBrowser(
        isOnScreen: Bool,
        close: (@MainActor () -> Void)?,
        showSettings: @escaping @MainActor () -> Void
    ) -> some View {
        TeamBrowserView(
            title: "Search",
            searchTab: TeamBrowserView.SearchTab(
                path: $searchPath,
                isOnScreen: isOnScreen,
                teamPage: { team in
                    AnyView(TeamPageBody(
                        team: team,
                        pages: pages,
                        isVisit: true,
                        showSettings: showSettings
                    ))
                },
                close: close
            )
        )
    }

    /// Home: the favorites' live games, the week's upcoming games and
    /// results, and headlines (`HomeView`). First in the bar, and where the app opens.
    private var homeTab: some TabContent<TeamRef.ID> {
        Tab(value: HomeTabs.homeID) {
            HomeView(
                teams: teams,
                addTeams: { showsBrowser = true },
                showSettings: { showsSettings = true },
                // Search's tab is in the bar at regular width.
                showSearch: searchIsTab ? nil : {
                    // From its first page each time, as a tab's root is.
                    searchPath = []
                    showsSearch = true
                },
                visits: visitPath(for: HomeTabs.homeID),
                visitPage: visitPage
            )
            .modifier(TabPageChrome(theme: brandTheme))
        } label: {
            Label("Home", systemImage: "house")
        }
        .accessibilityIdentifier("teamPicker.home")
    }

    /// A favorite's tab: its crest over its short name. `inMore` for a tab
    /// past the bar's room, listed under "More".
    private func teamTab(_ team: TeamRef, inMore: Bool) -> some TabContent<TeamRef.ID> {
        Tab(value: team.id) {
            teamPage(team, inMore: inMore)
                .modifier(TabPageChrome(theme: brandTheme))
        } label: {
            Label {
                // "Jayhawks WBB" beside "Jayhawks MBB", where one name
                // would be two tabs.
                Text(TeamTags.tabLabel(for: team, tag: TeamTags.tags(for: teams)[team.id]))
            } icon: {
                Image(uiImage: TabCrest.image(for: team, dark: colorScheme == .dark, scale: displayScale))
                    .renderingMode(.original)
            }
        }
        .accessibilityLabel(Text(team.displayName))
        .accessibilityIdentifier("teamPicker.team.\(team.id)")
    }

    /// Only the selected team's page is mounted, so only it loads and polls:
    /// leaving the page cancels its task. Every page used to stay mounted,
    /// each polling on its own. `pages` keeps each team's loaded data and
    /// scroll offset for when the reader comes back.
    ///
    /// Except under "More" (`inMore`). Picking a team from the More list
    /// pushes its tab on UIKit's More navigation controller without the
    /// tab view's selection ever hearing of it, so a page gated on the
    /// selection stayed the blank placeholder and never loaded
    /// (t_fa6748f4). A More tab's page is always mounted instead — its
    /// task still runs only while it's on screen — and coming on screen
    /// chooses its team, the same change a tap on a bar tab makes
    /// (`HomeRouting.teamChosen`).
    @ViewBuilder
    private func teamPage(_ team: TeamRef, inMore: Bool) -> some View {
        if inMore || team.id == selection {
            TeamPage(
                team: team,
                pages: pages,
                path: visitPath(for: team.id),
                showSettings: { showsSettings = true }
            )
            .id(team.id)
            .onAppear { choose(team.id) }
        } else {
            Theme.Surface.content
                .ignoresSafeArea()
        }
    }
}

/// Which team `Home` shows, and what becomes of a widget link, as plain
/// values: the view feeds it its state and applies the answer.
enum HomeRouting {
    struct State: Equatable, Sendable {
        /// The selected tab: a team's id, or `HomeTabs.homeID`.
        var selection: TeamRef.ID
        /// A widget link not yet handled (`Home.deepLinkedTeamID`).
        var pendingLink: TeamRef.ID?
        /// Whether Settings is open (`Home.showsSettings`). Nothing here
        /// closes it: not the selection moving off a removed team, not a
        /// link (A-5).
        var showsSettings = false
        /// Other teams' pages pushed over each favorite's page, by the
        /// favorite's id (`teamOpened`); none for most.
        var visits: [TeamRef.ID: [TeamVisit]] = [:]
        /// A game link's game, waiting on `pendingLink`, its team
        /// (`Home.deepLinkedGame`, R-3). Handled and cleared with it.
        var pendingGame: WidgetDeepLink.GameTarget? = nil
        /// The game whose sheet `Home` opens over its team's page, now
        /// selected (`Home.openGame`).
        var openGame: WidgetDeepLink.GameTarget? = nil
        /// A linked team that is not a favorite, for `Home` to resolve and
        /// open over a favorite's page (`linkedTeamResolved`); a game
        /// waiting on it stays in `pendingGame`.
        var pendingVisit: TeamRef.ID? = nil
    }

    /// The link's team has been selected (`selected`), or dropped: a game
    /// waiting on it is to open over the team's page, or is dropped too.
    private static func linkHandled(_ state: inout State, selected: Bool) {
        if selected, let game = state.pendingGame, game.teamID == state.selection {
            state.openGame = game
        }
        state.pendingGame = nil
    }

    /// The favorites have been resolved to `teams`, in order. Home stays
    /// selected, and so does Search while there's a team (following one
    /// from Search adds its tab without leaving Search); a team no longer
    /// among them falls back to the first, or to Home with none left, as
    /// Search does with none, there being no bar to hold it (H9). A link
    /// that arrived while the favorites were loading is handled now,
    /// selecting its team if it resolved and dropped either way.
    static func favoritesResolved(_ state: State, teams: [TeamRef.ID]) -> State {
        var next = state
        if next.selection == HomeTabs.searchID {
            if !HomeTabs.showsTabBar(teamCount: teams.count) {
                next.selection = HomeTabs.homeID
            }
        } else if next.selection != HomeTabs.homeID, !teams.contains(next.selection) {
            next.selection = teams.first ?? HomeTabs.homeID
        }
        // A tab that's gone takes the pages pushed over it along.
        next.visits = next.visits.filter { $0.key == HomeTabs.homeID || teams.contains($0.key) }
        if let id = next.pendingLink {
            next.pendingLink = nil
            if teams.contains(id) {
                next.selection = id
            }
            linkHandled(&next, selected: teams.contains(id))
        }
        return next
    }

    /// The reader chose `team`: tapped its tab in the bar, or picked it
    /// from the bar's "More" list, whose page coming on screen reports it
    /// (`Home.teamPage`). Either way the same change: the team is selected
    /// if it's one of `teams`, as Home's and Search's tabs always are.
    /// Settings and a pending link are left alone.
    static func teamChosen(_ state: State, team: TeamRef.ID, teams: [TeamRef.ID]) -> State {
        guard HomeTabs.isFixedTab(team) || teams.contains(team) else { return state }
        var next = state
        next.selection = team
        return next
    }

    /// Something on a page asked for `team`'s page (`TeamNavigator`), such
    /// as a leader tapped on a leaderboard.
    ///
    /// A favorite is selected, as a tap on its tab would, and shown at its
    /// own page: anything pushed over it is popped, so a player sheet asked
    /// for with it opens on the page on screen. Any other team's page is
    /// pushed over the selected tab's page, Home's or a favorite's, unless
    /// it's the one on top already. Search has its own stack, which `Home`
    /// pushes on instead (`searchPath`). Settings and a pending link are
    /// left alone.
    static func teamOpened(_ state: State, team: TeamRef, teams: [TeamRef.ID]) -> State {
        var next = state
        if teams.contains(team.id) {
            next.selection = team.id
            next.visits[team.id] = nil
            return next
        }
        // No tab to push it over.
        guard next.selection == HomeTabs.homeID || teams.contains(next.selection) else { return state }
        var path = next.visits[next.selection] ?? []
        if path.last?.team.id != team.id {
            path.append(TeamVisit(team: team))
        }
        next.visits[next.selection] = path
        return next
    }

    /// Where Search is once its placement changes with the width
    /// (`HomeTabs.searchIsTab`): open as the tab when it was open as the
    /// cover, and the other way round, the reader never losing it. With
    /// no tab to hold it, a selection on Search's goes back to Home's,
    /// which the cover is over.
    static func searchPlaced(selection: TeamRef.ID, showsCover: Bool, isTab: Bool) -> (selection: TeamRef.ID, showsCover: Bool) {
        if isTab {
            return (showsCover ? HomeTabs.searchID : selection, false)
        }
        if selection == HomeTabs.searchID {
            return (HomeTabs.homeID, true)
        }
        return (selection, showsCover)
    }

    /// The search tab's stack with `team`'s page pushed on it, for a page
    /// there that asked for it (`TeamNavigator`): any team, followed or
    /// not, since the reader is browsing in Search and a favorite's tab is
    /// a tap away. Not pushed again when it's the page on top, so a player
    /// asked for on that page opens over it.
    static func searchPath(_ path: [TeamBrowserView.Route], opening team: TeamRef) -> [TeamBrowserView.Route] {
        guard path.last?.pushedTeam?.id != team.id else { return path }
        return path + [.team(team)]
    }

    /// A widget link arrived (or `Home` appeared with one). Home's own
    /// link (`HomeTabs.homeID`) selects Home. A resolved team is selected at
    /// once; a favorite still resolving stays pending for
    /// `favoritesResolved`; a team that is not a favorite waits in
    /// `pendingVisit` for `Home` to resolve it, and opens over a favorite's
    /// page (`linkedTeamResolved`). It used to be dropped, leaving the app
    /// on whatever it showed last, which is where a widget showing a team
    /// the reader doesn't follow took them.
    /// A game waiting on the link opens with its team, or goes with it.
    static func linkChanged(_ state: State, teams: [TeamRef.ID], favoriteIDs: [TeamRef.ID]) -> State {
        guard let id = state.pendingLink else { return state }
        var next = state
        if id == HomeTabs.homeID {
            next.selection = HomeTabs.homeID
            next.pendingLink = nil
            next.pendingVisit = nil
            linkHandled(&next, selected: false)
        } else if teams.contains(id) {
            next.selection = id
            next.pendingLink = nil
            next.pendingVisit = nil
            linkHandled(&next, selected: true)
        } else if !favoriteIDs.contains(id) {
            next.pendingLink = nil
            next.pendingVisit = id
            // A game for another team waits no longer.
            if next.pendingGame?.teamID != id {
                next.pendingGame = nil
            }
        }
        return next
    }

    /// A linked team that is not a favorite (`pendingVisit`) resolved to
    /// `team`, or to `nil`. Its page is pushed over the selected favorite's,
    /// or, from Home, over the first favorite's, and a game waiting on it
    /// opens there. With no favorite to open it over, or no team, the link
    /// is dropped. A favorite by now is simply selected. Ignored if another
    /// link replaced it meanwhile.
    static func linkedTeamResolved(_ state: State, id: TeamRef.ID, team: TeamRef?, teams: [TeamRef.ID]) -> State {
        guard state.pendingVisit == id else { return state }
        var next = state
        next.pendingVisit = nil
        guard let team else {
            linkHandled(&next, selected: false)
            return next
        }
        if teams.contains(team.id) {
            next.selection = team.id
            linkHandled(&next, selected: true)
            return next
        }
        if !teams.contains(next.selection) {
            guard let first = teams.first else {
                linkHandled(&next, selected: false)
                return next
            }
            next.selection = first
        }
        next = teamOpened(next, team: team, teams: teams)
        if let game = next.pendingGame, game.teamID == team.id {
            next.openGame = game
        }
        next.pendingGame = nil
        return next
    }
}

/// A game a link opened, with the favorite whose page its sheet is over
/// (`Home.linkedGame`, R-3).
struct LinkedGame: Identifiable {
    let game: Game
    let team: TeamRef

    var id: String { game.gameID }
}

/// Another team's page pushed over a favorite's (`HomeRouting.teamOpened`):
/// a team that isn't followed, opened from something on a page.
struct TeamVisit: Hashable, Sendable {
    let team: TeamRef
}

/// A player whose sheet a team page is to open once it's on screen: asked
/// for with the team's page (`TeamNavigator.open`), as when a leader is
/// tapped on a leaderboard (t_8d15e070).
struct PendingPlayer: Equatable, Sendable {
    let teamID: TeamRef.ID
    /// The player's `id` on the team's roster: the ESPN athlete id.
    let playerID: String

    enum Outcome: Equatable, Sendable {
        /// Not for this page, or its roster is still loading: keep it.
        case wait
        /// Open this player's sheet, and forget the request.
        case present(String)
        /// The roster has answered without the player: forget it.
        case drop
    }

    /// What `teamID`'s page, its roster holding `rosterIDs` and in
    /// `rosterState`, does with the request.
    func outcome(teamID: TeamRef.ID, rosterIDs: [String], rosterState: SectionLoadState) -> Outcome {
        guard teamID == self.teamID else { return .wait }
        if rosterIDs.contains(playerID) { return .present(playerID) }
        return rosterState == .loading ? .wait : .drop
    }
}

/// How anything on a team page opens another team's page, and a player's
/// sheet on it (t_8d15e070). `Home` puts one in the environment, handles
/// each `request` (`HomeRouting.teamOpened`), and the team page on screen
/// takes the `pendingPlayer` meant for it.
@MainActor
@Observable
final class TeamNavigator {
    /// A team's page asked for and not yet handled by `Home`.
    private(set) var request: TeamRef?

    /// A player sheet asked for with `request`, until the team's page has
    /// opened it (`takePlayer`), so it opens once.
    private(set) var pendingPlayer: PendingPlayer?

    /// The lookup behind `open(teamID:playerID:)`, so a later tap wins.
    @ObservationIgnored private var resolving: Task<Void, Never>?

    /// Opens `team`'s page — its tab if it's a favorite, else pushed over
    /// the page on screen — and then, given `playerID`, that player's
    /// sheet on it. A request without a player clears any earlier one.
    func open(_ team: TeamRef, playerID: String? = nil) {
        resolving?.cancel()
        resolving = nil
        pendingPlayer = playerID.map { PendingPlayer(teamID: team.id, playerID: $0) }
        request = team
    }

    /// `open(_:playerID:)` for a team known only by its id, such as a
    /// leader's: looked up in the catalog first, else its placeholder.
    func open(teamID: TeamRef.ID, playerID: String? = nil) {
        resolving?.cancel()
        resolving = Task {
            let found = await FavoritesStore.resolve(teamID, within: .seconds(2))
            guard !Task.isCancelled, let team = found ?? TeamRef.placeholder(id: teamID) else { return }
            open(team, playerID: playerID)
        }
    }

    /// `open(_:playerID:)` for a team drawn from a feed, such as the one
    /// behind a crest (`openTeamLink`): the catalog's team of that id when
    /// it has one, with its colours and crests, else `team` as given.
    func open(resolving team: TeamRef) {
        resolving?.cancel()
        resolving = Task {
            LinkTrace.add("navigator resolving \(team.id)")
            let found = await FavoritesStore.resolve(team.id, within: .seconds(2))
            LinkTrace.add("navigator resolved found=\(found != nil) cancelled=\(Task.isCancelled)")
            guard !Task.isCancelled else { return }
            open(found ?? team)
        }
    }

    /// The request, handed to `Home` once.
    func takeRequest() -> TeamRef? {
        defer { request = nil }
        return request
    }

    /// The player whose sheet `teamID`'s page opens now, if any: the
    /// pending one when the page's roster lists them. Cleared once taken,
    /// or once the roster has answered without them, so it never opens
    /// twice.
    func takePlayer(for teamID: TeamRef.ID, rosterIDs: [String], rosterState: SectionLoadState) -> String? {
        guard let pending = pendingPlayer else { return nil }
        switch pending.outcome(teamID: teamID, rosterIDs: rosterIDs, rosterState: rosterState) {
        case .wait:
            return nil
        case .present(let id):
            pendingPlayer = nil
            return id
        case .drop:
            pendingPlayer = nil
            return nil
        }
    }
}

/// How a team page's hero gives way to its bar as the page scrolls, as
/// plain arithmetic on the scroll offset: 0 at rest, rising as the page
/// scrolls up, negative on a pull. The hero starts at the bar's foot, so
/// its own height is the whole of its travel.
enum TeamHeroCollapse {
    /// The furthest pull the hero's light stretches with.
    static let maximumPull: CGFloat = 240

    /// How far the hero has scrolled under the bar, 0 at rest to 1 once
    /// the page has reached the bar (`Theme.heroCollapseProgress`). Before
    /// the hero has been measured, any scroll at all counts as collapsed.
    static func progress(offset: CGFloat, heroHeight: CGFloat) -> CGFloat {
        Theme.heroCollapseProgress(offset: offset, heroHeight: max(heroHeight, 0), barHeight: 0)
    }

    /// `offset` held to the range the hero's drawing depends on, in whole
    /// points: a pull no further than `maximumPull`, a scroll no further
    /// than the hero's height. Past either the hero is drawn the same, so
    /// the rest of the page scrolls without redrawing it.
    static func heldOffset(_ offset: CGFloat, heroHeight: CGFloat) -> CGFloat {
        min(max(offset, -maximumPull), max(heroHeight, 0)).rounded()
    }

    /// Whether the bar has taken over from the hero at `progress`: its
    /// title is showing (`Theme.heroCompactOpacity`), over the bar's own
    /// background rather than the team's colour.
    static func showsBarTitle(progress: CGFloat, reduceMotion: Bool) -> Bool {
        Theme.heroCompactOpacity(progress: progress, reduceMotion: reduceMotion) > 0
    }

    /// The opacity of the team colour behind the hero: whole while the
    /// hero is on show, fading out as the bar's title fades in, and gone
    /// by the time the page reaches the bar. The page's top edge dissolves
    /// under the bar, so nothing of the hero's colour may be left behind
    /// it to show through.
    static func backdropOpacity(progress: CGFloat, reduceMotion: Bool) -> CGFloat {
        1 - Theme.heroCompactOpacity(progress: progress, reduceMotion: reduceMotion)
    }

    /// How far the page is pulled down past its top; 0 when it isn't.
    static func pull(offset: CGFloat) -> CGFloat {
        max(-offset, 0)
    }

    /// How far the hero's watermark has moved up: half as far as the page
    /// has scrolled, so it drifts behind the hero's text. Still under
    /// Reduce Motion, and on a pull.
    static func watermarkShift(offset: CGFloat, reduceMotion: Bool) -> CGFloat {
        reduceMotion ? 0 : -max(offset, 0) / 2
    }
}

/// What a team page's scrolling content and the page around it
/// (`TeamPage`) tell each other: how tall the hero at the top of the page
/// is, and how far it has collapsed under the bar. The offset is held to
/// the hero's own range and the flag changes only as its threshold is
/// crossed, so scrolling the rest of the page redraws nothing.
@MainActor
@Observable
final class TeamPageChrome {
    /// The hero's height (`TeamPageHeader`), from the bar's foot to the
    /// page's top, which the team colour behind it must cover.
    var headerHeight: CGFloat

    /// The page's scroll offset within the hero's range
    /// (`TeamHeroCollapse.heldOffset`): what the hero's fade, the bar
    /// title's and the backdrop's stretch are drawn from.
    private(set) var heroOffset: CGFloat = 0

    /// Whether the bar has taken over from the hero
    /// (`TeamHeroCollapse.showsBarTitle`): its title shows and speaks for
    /// the page to VoiceOver, and the bar is drawn for the page, on its
    /// own background in label ink, rather than for the team colour.
    private(set) var showsBarTitle = false

    /// The page's scroll offset as last reported, whatever its range.
    @ObservationIgnored private var offset: CGFloat

    /// What pulling the page down does: set by the content, which owns the
    /// team's model (`TeamModel.refreshAll()`, C-1). Not drawn, so not
    /// observed.
    @ObservationIgnored var refresh: (@MainActor @Sendable () async -> Void)?

    /// A page opened where it was left: the hero's height as last measured
    /// and the offset the page is about to be restored to, so a reopened
    /// page draws its bar right from its first frame.
    init(headerHeight: CGFloat = 0, offset: CGFloat = 0) {
        self.headerHeight = headerHeight
        self.offset = offset
        update(reduceMotion: false)
    }

    /// How far the hero has collapsed, 0 to 1.
    var collapseProgress: CGFloat {
        TeamHeroCollapse.progress(offset: heroOffset, heroHeight: headerHeight)
    }

    /// The hero's own opacity: it fades out as it scrolls under the bar.
    var heroContentOpacity: CGFloat {
        1 - collapseProgress
    }

    /// The page scrolled to `offset`.
    func scrolled(to offset: CGFloat, reduceMotion: Bool) {
        self.offset = offset
        update(reduceMotion: reduceMotion)
    }

    /// Works the hero's state out again from the last offset: after a
    /// scroll, or once the hero's height is known or has changed.
    func update(reduceMotion: Bool) {
        let held = TeamHeroCollapse.heldOffset(offset, heroHeight: headerHeight)
        if held != heroOffset {
            heroOffset = held
        }
        let progress = TeamHeroCollapse.progress(offset: offset, heroHeight: headerHeight)
        let shows = TeamHeroCollapse.showsBarTitle(progress: progress, reduceMotion: reduceMotion)
        if shows != showsBarTitle {
            showsBarTitle = shows
        }
    }
}

/// One team's scrolling page: a hero in the team's colour that runs up
/// under the status bar, holding the team's crest and name, record and
/// next game, and below it the page of sections, lit by the same colour
/// (UI-1, t_5478d64e).
///
/// Layered back to front: the team colour and its light
/// (`TeamHeroBackdrop`), which never scroll; then the scroll view, whose
/// hero has no background of its own and whose page is opaque; then the
/// system bar. At rest the bar is clear and holds only its buttons, on
/// glass tinted for the team colour. As the hero scrolls under it the
/// hero fades; over the last of its collapse the team colour behind it
/// fades out too and the bar takes over: the system's bar material, its
/// own crest and name in label ink (`TeamBarTitle`), plain glass. By the
/// time the page reaches the bar none of the team colour is left behind
/// it, so nothing shows through where the page's edge dissolves under the
/// bar. The crest is drawn in one place at a time.
///
/// A favorite's tab holds its page in a navigation stack, over which
/// other teams' pages are pushed (`TeamVisit`, t_8d15e070): each the same
/// page (`TeamPageBody`), with a back button and the follow button.
private struct TeamPage: View {
    let team: TeamRef
    let pages: TeamPages
    /// The other teams' pages pushed over this one.
    @Binding var path: [TeamVisit]
    /// Opens Settings, which `Home` presents so that it outlives the page
    /// (A-5).
    let showSettings: @MainActor () -> Void

    var body: some View {
        NavigationStack(path: $path) {
            TeamPageBody(team: team, pages: pages, isVisit: false, showSettings: showSettings)
                .navigationDestination(for: TeamVisit.self) { visit in
                    TeamPageBody(team: visit.team, pages: pages, isVisit: true, showSettings: showSettings)
                        .onAppear { LinkTrace.add("visit page appeared \(visit.team.id) over \(team.id)") }
                        .onDisappear { LinkTrace.add("visit page disappeared \(visit.team.id)") }
                }
                .onChange(of: path) { old, new in
                    LinkTrace.add("tab \(team.id) path \(old.map(\.team.id)) -> \(new.map(\.team.id))")
                }
        }
    }
}

/// The page is mounted only while it's on screen, so it reports its scroll
/// offset and its hero's height to `pages` as they change and opens where
/// it was left through a `ScrollPosition`.
private struct TeamPageBody: View {
    let team: TeamRef
    /// Keeps the team's model and scroll offset while the page is not
    /// mounted.
    let pages: TeamPages
    /// Pushed over a favorite's page for a team that wasn't followed
    /// (`TeamVisit`): the bar has the follow button and a back button.
    let isVisit: Bool
    let showSettings: @MainActor () -> Void

    @State private var position = ScrollPosition(edge: .top)

    @State private var chrome: TeamPageChrome

    @Environment(\.containerSize) private var containerSize
    @Environment(\.colorScheme) private var colorScheme

    private var settings = AdaptiveSettings()

    init(team: TeamRef, pages: TeamPages, isVisit: Bool, showSettings: @escaping @MainActor () -> Void) {
        self.team = team
        self.pages = pages
        self.isVisit = isVisit
        self.showSettings = showSettings
        // Where the page was left, so a reopened page's bar doesn't flash
        // the hero's colours before its first scroll event.
        _chrome = State(initialValue: TeamPageChrome(
            headerHeight: pages.heroHeight(for: team.id),
            offset: pages.scrollOffset(for: team.id)
        ))
    }

    /// Every colour of the hero, derived once: the backdrop, the hero's
    /// own text (handed down the environment to `TeamHomeLayout`) and the
    /// bar's chrome all draw from it. The team's colour, or the fallback
    /// its badge takes when the feed has none.
    private var palette: Theme.HeroPalette {
        Theme.HeroPalette(
            fillHex: TeamColors.fillHex(for: team),
            scheme: colorScheme,
            intensity: settings.ambientIntensity
        )
    }

    /// The bar's own background. Over the hero, clear but there: the
    /// bar's colour scheme only holds over a background that is. Once the
    /// bar has taken over, the system's bar material, or the opaque card
    /// colour under Reduce Transparency.
    private func barBackground(compact: Bool) -> AnyShapeStyle {
        if !compact {
            return AnyShapeStyle(Color.clear)
        }
        if settings.reduceTransparency {
            return AnyShapeStyle(Theme.Surface.contentCard)
        }
        return AnyShapeStyle(Material.bar)
    }

    var body: some View {
        let palette: Theme.HeroPalette = palette
        let compact: Bool = chrome.showsBarTitle
        let barScheme: ColorScheme? = compact ? nil : palette.barScheme
        ZStack(alignment: .top) {
            // The team colour and its light. It never scrolls: the page
            // covers it. It runs up under the navigation bar and the
            // status bar, and out under any side insets (H-5, B5).
            TeamHeroBackdrop(
                team: team,
                palette: palette,
                chrome: chrome,
                reduceMotion: settings.reduceMotion,
                groundDepth: containerSize.height / 2
            )
            // Drawn past the page's frame, never sized past it. The ground
            // under a tall hero (a long name, large text) is taller than
            // the screen, and a stack that grew to hold it was centred on
            // the screen: the page slid up under the bar by half the
            // excess, and lost its top inset with it.
            .frame(minHeight: 0, maxHeight: .infinity, alignment: .top)

            // Not ignoring the top safe area: the scroll view starts its
            // content — the hero, then the page — below the navigation
            // bar and scrolls it under the bar. Full width:
            // `TeamHomeLayout` insets its own sections (T-4).
            ScrollView(.vertical) {
                TeamHomeView(team: team, pages: pages)
            }
            .environment(\.heroPalette, palette)
            .scrollIndicators(.hidden)
            // Pull to refresh every feed, whatever its age (C-1). The
            // content sets what that does; the spinner shows until every
            // feed has answered.
            .refreshable { [chrome] in
                await chrome.refresh?()
            }
            // The page scrolls under the tab bar and, once the hero has
            // gone, under the navigation bar: the soft edge fades it at
            // both, so neither bar fights the cards for legibility (T-5,
            // B5). What it fades to is whatever is behind the scroll view,
            // which is why the backdrop is gone by then.
            .scrollEdgeEffectStyle(.soft, for: [.top, .bottom])
            .scrollBounceBehavior(.basedOnSize)
            .scrollPosition($position)
            .onScrollGeometryChange(for: CGFloat.self) { geometry in
                geometry.contentOffset.y + geometry.contentInsets.top
            } action: { _, offset in
                pages.setScrollOffset(max(offset, 0), for: team.id)
                chrome.scrolled(to: offset, reduceMotion: settings.reduceMotion)
            }
            .onAppear {
                // The team's model outlives the page, so its content is
                // already laid out at full height here.
                let savedOffset = pages.scrollOffset(for: team.id)
                if savedOffset > 0 {
                    position.scrollTo(point: CGPoint(x: 0, y: savedOffset))
                }
                chrome.update(reduceMotion: settings.reduceMotion)
            }
        }
        // The grouped page behind the hero, showing past the foot of the
        // page and under the tab bar, the colour of the page.
        .background(Theme.Surface.content)
        .environment(chrome)
        // This team's own crests open nothing here: the reader is on its
        // page. Every other team's opens that team's.
        .environment(\.teamLinkPageID, team.id)
        // The hero measured, or grown with its text: kept for the page's
        // next visit, and the collapse worked out against it.
        .onChange(of: chrome.headerHeight) { _, height in
            pages.setHeroHeight(height, for: team.id)
            chrome.update(reduceMotion: settings.reduceMotion)
        }
        .navigationTitle(team.displayName)
        .toolbarTitleDisplayMode(.inline)
        .toolbar {
            // The crest and name, once the hero's own have scrolled under
            // the bar; nothing until then.
            ToolbarItem(placement: .principal) {
                TeamBarTitle(team: team, chrome: chrome, pageScheme: colorScheme)
            }
            // A title, not a button: no glass behind it.
            .sharedBackgroundVisibility(.hidden)

            // Beside the gear on a team that wasn't followed when its page
            // opened, or opened from Search; never on a favorite's own page
            // (t_8d15e070). The bar's one prominent control.
            if isVisit {
                ToolbarItem(placement: .topBarTrailing) {
                    FollowTeamButton(team: team, palette: palette, isCompact: compact)
                }
                .sharedBackgroundVisibility(.hidden)
            }

            ToolbarItem(placement: .topBarTrailing) {
                // Its own glass rather than the bar's shared glass, which
                // tinted the glyph with the team colour beneath it (the
                // Chiefs' gear read pink): tinted for the team colour over
                // the hero, plain over the page.
                ChromeButton(
                    systemImage: "gearshape",
                    label: "Settings",
                    style: compact ? ChromeStyle.bar : ChromeStyle.onTeam(fillHex: palette.fillHex),
                    identifier: "home.settings"
                ) {
                    showSettings()
                }
            }
            .sharedBackgroundVisibility(.hidden)
        }
        .toolbarBackground(barBackground(compact: compact), for: .navigationBar)
        .toolbarBackgroundVisibility(.visible, for: .navigationBar)
        // Over the hero, the scheme that reads on the team colour, for
        // the system's back button; once the bar has taken over, the
        // app's own.
        .toolbarColorScheme(barScheme, for: .navigationBar)
    }
}

/// The team colour behind a team page's hero, and its light
/// (`HeroBackdrop`): framed from the top of the screen to the hero's foot,
/// with the team's crest faint at its trailing edge. Pulled down, it
/// stretches with the page; scrolled, its crest drifts up at half the
/// page's pace. Neither under Reduce Motion. Beneath it a flat ground in
/// the colour its foot ends on, so a pull never shows the page's grey
/// between the hero and the page. All of it fades out over the last of the
/// hero's collapse (`TeamHeroCollapse.backdropOpacity`): the page's top
/// edge dissolves under the bar, and what shows through there must be the
/// page's own ground, not the team colour.
///
/// Its own view, so only the backdrop is drawn again as the hero scrolls.
private struct TeamHeroBackdrop: View {
    let team: TeamRef
    let palette: Theme.HeroPalette
    let chrome: TeamPageChrome
    let reduceMotion: Bool
    /// How far below the hero the flat ground runs: further than any pull.
    let groundDepth: CGFloat

    /// The watermark crest's side.
    private static var watermarkSize: CGFloat { 280 }

    var body: some View {
        let offset: CGFloat = chrome.heroOffset
        let pull: CGFloat = reduceMotion ? 0 : TeamHeroCollapse.pull(offset: offset)
        // In light mode the page rises over the hero with rounded corners,
        // which the backdrop runs on beneath; in dark its foot fades into
        // the page's own colour exactly where the page starts.
        let overlap: CGFloat = palette.isDark ? 0 : Theme.Radius.page
        let shift: CGFloat = TeamHeroCollapse.watermarkShift(offset: offset, reduceMotion: reduceMotion)
        let opacity: CGFloat = TeamHeroCollapse.backdropOpacity(
            progress: chrome.collapseProgress,
            reduceMotion: reduceMotion
        )
        ZStack(alignment: .top) {
            Color.clear
                .frame(height: chrome.headerHeight + groundDepth)
                .frame(maxWidth: .infinity)
                .background {
                    (palette.isDark ? palette.pageTop : palette.foot)
                        .ignoresSafeArea(edges: [.top, .horizontal])
                }

            // A clear frame carries the height from the bar's foot; the
            // backdrop behind it takes the top safe area too, which makes
            // its frame the hero's: the top of the screen to its foot.
            Color.clear
                .frame(height: chrome.headerHeight + overlap + pull)
                .frame(maxWidth: .infinity)
                .background {
                    HeroBackdrop(palette: palette) {
                        watermark(shift: shift)
                    }
                    .ignoresSafeArea(edges: [.top, .horizontal])
                }
        }
        .opacity(Double(opacity))
        // Scrolling drives the fade itself; under Reduce Motion it is a
        // switch, which cross-fades.
        .animation(reduceMotion ? Theme.Motion.reducedFade : nil, value: opacity)
        .accessibilityHidden(true)
    }

    /// The team's crest, large and faint, flattened towards grey so it
    /// reads as light on the colour rather than as a second crest.
    private func watermark(shift: CGFloat) -> some View {
        Color.clear
            .overlay(alignment: .trailing) {
                TeamLogo(team: team, size: Self.watermarkSize, forceVariant: .default)
                    .withoutTeamLinks()
                    .opacity(palette.isDark ? 0.07 : 0.1)
                    .saturation(0.1)
                    .contrast(0.5)
                    .offset(x: Self.watermarkSize / 3, y: shift)
            }
            .clipped()
    }
}

/// The follow button in a visited team's bar (`TeamVisit`, t_8d15e070), and
/// on a page opened from Search: "Follow" with a plus, which follows the
/// team (`FavoritesStore.toggle`, which adds it), so its tab joins the bar
/// while the page stays on screen.
///
/// The bar's one prominent control while the team isn't followed: an
/// opaque capsule in the hero's ink, the words in the team colour, as a
/// hero's button is (F2). Followed, it quietens to "Following" with a
/// checkmark on the bar's glass, like the gear beside it. Once the bar has
/// taken over from the hero, the same two in the page's inks.
///
/// Undo is the same button: a second tap unfollows the team and turns it
/// back into "Follow". A toggle rather than a timed "Added — Undo" banner,
/// so undoing is never a race against a timer and reads the same to
/// VoiceOver. A favorite's own page has no button: it's followed already,
/// and Settings is where teams are unfollowed.
private struct FollowTeamButton: View {
    let team: TeamRef
    /// The hero's colours (`TeamPageBody.palette`).
    let palette: Theme.HeroPalette
    /// Whether the bar has taken over from the hero
    /// (`TeamPageChrome.showsBarTitle`).
    let isCompact: Bool

    private var store: FavoritesStore { .shared }

    var body: some View {
        let followed = store.isFavorite(team.id)
        Button {
            store.toggle(team)
        } label: {
            Label(
                followed ? "Following" : "Follow",
                systemImage: followed ? "checkmark" : "plus"
            )
            .labelStyle(.titleAndIcon)
            .font(Theme.Typography.headerLink)
            .lineLimit(1)
            .contentTransition(.symbolEffect(.replace))
            .padding(.horizontal, Theme.Grid.x2)
            .frame(minHeight: Theme.Layout.Control.prominent)
            .contentShape(.capsule)
            .modifier(FollowSurface(followed: followed, palette: palette, isCompact: isCompact))
        }
        .buttonStyle(.plain)
        .motionAnimation(Theme.Motion.stateChange, value: followed)
        // The bar doesn't grow with the text: past this, the large content
        // viewer shows it, as for the system's bar buttons.
        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
        .accessibilityShowsLargeContentViewer()
        .accessibilityLabel(followed ? "Following \(team.displayName)" : "Follow \(team.displayName)")
        .accessibilityHint(followed ? "Unfollows the team." : "Adds the team to your teams.")
        .accessibilityAddTraits(followed ? .isSelected : [])
        .accessibilityIdentifier("teamPage.follow")
        .sensoryFeedback(.selection, trigger: followed)
    }
}

/// What the follow button is drawn on: followed, the bar's glass (tinted
/// for the team colour over the hero, plain once the bar has taken over);
/// not yet, an opaque capsule, the hero's button over the hero and an
/// inverted one after.
private struct FollowSurface: ViewModifier {
    let followed: Bool
    let palette: Theme.HeroPalette
    let isCompact: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if followed {
            content
                .chromeGlass(isCompact ? ChromeStyle.bar : ChromeStyle.onTeam(fillHex: palette.fillHex), in: Capsule())
        } else {
            content
                .foregroundStyle(isCompact ? Theme.Surface.inverseInk : palette.buttonLabel)
                .background(isCompact ? Color.primary : palette.button, in: Capsule())
        }
    }
}

/// A team page's bar title: the team's crest and its name, which take over
/// from the hero's own as it scrolls under the bar, fading in over the
/// last quarter of its collapse (`Theme.heroCompactOpacity`); under Reduce
/// Motion a short cross-fade near its end. By then the bar is the system's
/// own, so they are drawn in label ink, the crest as any row draws it.
///
/// Not in the bar at all until then: a bar's item stays in the
/// accessibility tree whatever hides it, and at rest the hero's name is
/// the page's one header (`TeamPageHeader`).
private struct TeamBarTitle: View {
    let team: TeamRef
    /// The page's chrome, which says how far the hero has collapsed.
    let chrome: TeamPageChrome
    /// The app's colour scheme, as the page has it. The bar's own follows
    /// the team colour while the hero is under it, so the label ink is
    /// taken from the page's.
    let pageScheme: ColorScheme

    @ScaledMetric(relativeTo: .headline) private var crestSize: CGFloat = 28

    private var settings = AdaptiveSettings()

    init(team: TeamRef, chrome: TeamPageChrome, pageScheme: ColorScheme) {
        self.team = team
        self.chrome = chrome
        self.pageScheme = pageScheme
    }

    var body: some View {
        let shows: Bool = chrome.showsBarTitle
        Group {
            if shows {
                title
                    .transition(.opacity)
            } else {
                // Holds the bar's title slot, so the system doesn't set
                // the navigation title there. Nothing to see or to hear.
                Color.clear
                    .frame(width: 1, height: 1)
            }
        }
        // Scrolling drives the fade itself; under Reduce Motion it is a
        // switch, which cross-fades.
        .animation(settings.reduceMotion ? Theme.Motion.reducedFade : nil, value: shows)
    }

    private var title: some View {
        // Capped: the bar doesn't grow with the text.
        let size: CGFloat = min(crestSize, 36)
        let dark: Bool = pageScheme == .dark
        let opacity: CGFloat = Theme.heroCompactOpacity(
            progress: chrome.collapseProgress,
            reduceMotion: settings.reduceMotion
        )
        // The crest drawn for the bar's ground in the page's appearance.
        let variant: LogoVariant = TeamColors.logoVariant(for: team, onBackground: dark ? "1C1C1E" : "F2F2F7")
        return HStack(spacing: Theme.Grid.x1) {
            TeamLogo(team: team, size: size, forceVariant: variant)
                .withoutTeamLinks()
                .frame(width: size, height: size)
                .accessibilityHidden(true)

            Text(team.displayName)
                .font(Theme.Typography.headline)
                .lineLimit(1)
                .foregroundStyle(dark ? Color.white : Color.black)
        }
        // The bar doesn't grow with the text.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .opacity(Double(opacity))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(team.displayName)
        .accessibilityAddTraits(.isHeader)
        .accessibilityIdentifier("teamPage.header")
    }
}

/// A team's crest straight on a colour, as a team page's hero and bar
/// draw it (`TeamPageHeader`, `TeamBarTitle`): the crest variant for that
/// colour, nothing behind
/// it, and only where it would blend in (`BarCrest.needsOutline`) a
/// die-cut contour in the colour's ink around its own shape
/// (`CrestOutline`), like a sticker, rather than a disc behind it. The
/// app's crest on any team-colour background: Home's hero and cards, the
/// bar. Decorative: the name beside it says whose it is.
struct CutoutCrest: View {
    let team: TeamRef
    let size: CGFloat
    /// The colour the crest sits on, as six hex digits: the team colour
    /// of the card, hero or bar behind it (`TeamColors.fillHex(for:)`).
    let onHex: String

    var body: some View {
        let variant = TeamColors.logoVariant(for: team, onBackground: onHex)
        let outlined = BarCrest.needsOutline(team: team, variant: variant, onHex: onHex)
        TeamLogo(team: team, size: size, forceVariant: variant)
            .frame(width: size, height: size)
            .modifier(CrestOutline(isOn: outlined, inkHex: TeamColors.inkHex(on: onHex)))
            .accessibilityHidden(true)
    }
}

/// A bar crest that would blend into the bar (`BarCrest.needsOutline`),
/// set off from it without a shape behind it: a hairline in the bar's ink
/// traced around the crest's own silhouette — its alpha shadowed a point
/// each way, so the line follows the artwork's edge — and a soft shadow in
/// the same ink beneath. The ink is white or black against the team colour,
/// whatever the app's appearance, so the crest reads in light and dark.
private struct CrestOutline: ViewModifier {
    let isOn: Bool
    let inkHex: String

    private var ink: Color { Color(hexString: inkHex) }

    func body(content: Content) -> some View {
        if isOn {
            content
                // One layer, so the outline traces the whole crest rather
                // than each piece of it.
                .compositingGroup()
                .shadow(color: ink, radius: 0, x: BarCrest.outlineWidth, y: 0)
                .shadow(color: ink, radius: 0, x: -BarCrest.outlineWidth, y: 0)
                .shadow(color: ink, radius: 0, x: 0, y: BarCrest.outlineWidth)
                .shadow(color: ink, radius: 0, x: 0, y: -BarCrest.outlineWidth)
                .shadow(color: ink.opacity(0.35), radius: 2, x: 0, y: 1)
        } else {
            content
        }
    }
}

/// How Home's tab and the favorites' tabs fit the system tab bar: adding
/// teams is in Settings (t_fa6748f4).
enum HomeTabs {
    /// The most items a compact-width tab bar shows. With more tabs it
    /// shows one fewer and a "More" item listing the rest.
    static let compactCapacity = 5

    /// Home's tab value (`Home.selection`). Not a `TeamRef.ID`, which is
    /// always `"sport/league:id"`, so it never names a team.
    static let homeID: TeamRef.ID = "home"

    /// The search tab's value (`Home.selection`): like `homeID`, never a
    /// team's id.
    static let searchID: TeamRef.ID = "search"

    /// Whether Search is a tab in the bar: at regular width, where the
    /// bar has room for every team beside it. At compact width the system
    /// counts a search-role tab among the bar's five slots, though it
    /// draws it apart: with four favorites that left Home, two teams,
    /// "More" and Search, and the other two teams' pages under the More
    /// list's own bar. There Search is a button in Home's bar instead
    /// (`Home.showsSearch`), and Home and four teams fill the bar.
    static func searchIsTab(isCompactWidth: Bool) -> Bool {
        !isCompactWidth
    }

    /// The tabs that aren't a favorite's: Home's, and Search's where it is
    /// a tab (`searchIsTab`). The favorites get the rest of the bar's room.
    static func fixedTabCount(searchIsTab: Bool) -> Int {
        searchIsTab ? 2 : 1
    }

    /// Whether `tab` is one of the tabs that's always there with the bar:
    /// Home's or Search's.
    static func isFixedTab(_ tab: TeamRef.ID) -> Bool {
        tab == homeID || tab == searchID
    }

    /// The team whose score alerts the presenter skips while `tab` is
    /// selected (`ScoreAlertForeground.teamID`, C-8): the tab's team, or
    /// none on Home or Search, which aren't one favorite's.
    static func alertTeamID(forTab tab: TeamRef.ID) -> TeamRef.ID? {
        isFixedTab(tab) ? nil : tab
    }

    /// How many of `teamCount` favorites' tabs the bar itself shows, in
    /// order, for a bar of `barCapacity` (no limit for `nil`): all of them
    /// while they fit, otherwise one fewer than the capacity, the last slot
    /// going to "More". The rest are listed under "More".
    static func barCount(teamCount: Int, barCapacity: Int?) -> Int {
        guard let barCapacity, teamCount > barCapacity else { return teamCount }
        return max(0, barCapacity - 1)
    }

    /// Whether `Home` shows the tab bar for `teamCount` favorites: only with
    /// a team to switch to. With none, a bar holding Home alone offered
    /// nothing; the empty state stands alone until the first team (H9).
    static func showsTabBar(teamCount: Int) -> Bool {
        teamCount > 0
    }

    /// Whether the selected tab is drawn in full-strength label ink rather
    /// than the theme's accent (A4): for a theme whose accent is a grey
    /// (Graphite's), which made the selected tab dimmer than the others'
    /// white labels in dark mode. A colourful accent stands out by its
    /// colour, and keeps it.
    static func selectedTabUsesLabelInk(_ theme: BrandTheme) -> Bool {
        let accents = [theme.accentLightHex, theme.accentDarkHex].compactMap { $0 }
        guard !accents.isEmpty else { return false }
        return accents.contains { TeamColors.hue(hex: $0) == nil }
    }

    /// `selectedTabUsesLabelInk(_:)`, or label ink whatever the theme where
    /// the bar floats over the pages' heroes (`floatsOverHero`: the top
    /// bar at regular width). There the selected tab's label sits on glass
    /// over a team colour, where a theme's accent measured under 3:1 on
    /// the Chiefs' red; label ink is the bar's own, which follows the
    /// glass.
    static func selectedTabUsesLabelInk(_ theme: BrandTheme, floatsOverHero: Bool) -> Bool {
        floatsOverHero || selectedTabUsesLabelInk(theme)
    }

    /// Whether the tab bar gets an opaque background (A1): under Reduce
    /// Transparency, the system's or the stand-in a UI test asks for at
    /// launch (`Theme.LaunchAccessibility`), as the other primitives honour
    /// it, so rows never show through the bar.
    static func opaqueBar(systemReduceTransparency: Bool, launch: Theme.LaunchAccessibility = .current) -> Bool {
        systemReduceTransparency || launch.reduceTransparency
    }
}

/// What every tab's page sets on the bar and under it: the theme's tint
/// back for the page's own controls (the tab view's may be label ink, A4),
/// and under Reduce Transparency an opaque tab bar (A1), where the glass
/// let the rows beneath show through. The floating bar draws no
/// background of its own for the system to fill, so the page also ends in
/// an opaque band exactly as tall as the bar's safe area, and no row is
/// ever under the bar.
private struct TabPageChrome: ViewModifier {
    let theme: BrandTheme

    @Environment(\.accessibilityReduceTransparency) private var systemReduceTransparency

    @ViewBuilder
    func body(content: Content) -> some View {
        let tinted = content.tint(theme.accentColor)
        if HomeTabs.opaqueBar(systemReduceTransparency: systemReduceTransparency) {
            tinted
                .toolbarBackground(Theme.Surface.contentCard, for: .tabBar)
                .toolbarBackgroundVisibility(.visible, for: .tabBar)
                .overlay(alignment: .bottom) {
                    // A zero-height view at the foot of the safe area,
                    // whose background takes the bottom safe area: the
                    // tab bar's and the home indicator's.
                    Color.clear
                        .frame(height: 0)
                        .background(alignment: .top) {
                            Theme.Surface.content
                                .ignoresSafeArea(.container, edges: .bottom)
                        }
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
        } else {
            tinted
        }
    }
}

/// A favorite's crest as a tab item's image.
///
/// A tab item is a `UITabBarItem` underneath: SwiftUI takes one finished
/// image from its label, and a view that loads one later (`TeamLogo`,
/// `RemoteImage`) never reaches the bar. So the image is drawn here from
/// what is on hand: the crest stored in `LogoStore` (for the scheme's
/// variant, else the default one), the bundled asset, or the team's
/// `MonogramTeam` badge, with the sport's symbol as a last resort. `Home`
/// fetches missing crests into `LogoStore` (`prefetch`) and redraws the items
/// as they land.
///
/// Drawn at a fixed tab-icon size and kept in full colour
/// (`.alwaysOriginal`): a template-rendered crest would be a flat
/// silhouette.
@MainActor
enum TabCrest {
    /// About a standard tab bar icon.
    static let size: CGFloat = 28

    /// Crests already drawn, by team, scale and source (`sourceKey`). An
    /// `NSCache`, so it gives memory back under pressure (A-17).
    private static let drawn: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 100
        return cache
    }()

    /// The variant for the colour scheme, as `TeamLogo` picks it.
    static func variant(for team: TeamRef, dark: Bool) -> LogoVariant {
        dark && LogoStore.sourceURL(for: team, variant: .dark) != nil ? .dark : .default
    }

    static func image(for team: TeamRef, dark: Bool, scale: CGFloat) -> UIImage {
        let source = source(for: team, dark: dark)
        let key = "\(team.id)|\(scale)|\(source.key)" as NSString
        if let image = drawn.object(forKey: key) {
            return image
        }
        let image = draw(source.image ?? monogram(team, scale: scale), scale: scale)
        drawn.setObject(image, forKey: key)
        return image
    }

    /// A key for a stored crest that changes whenever the file does: its
    /// path and modification date. Never the decoded image's identity,
    /// which `LogoStore`'s cache may evict and reallocate at the same
    /// address for another crest (A-17).
    nonisolated static func sourceKey(path: String, modified: Date?) -> String {
        "file:\(path)@\(modified?.timeIntervalSinceReferenceDate ?? 0)"
    }

    /// The stored crest's `sourceKey`.
    static func sourceKey(of file: URL) -> String {
        let modified = try? file.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
        return sourceKey(path: file.path(percentEncoded: false), modified: modified)
    }

    /// What the tab item is drawn from — the stored crest for the scheme's
    /// variant, else the default one, else the bundled asset — and a key
    /// naming it. `nil` with `"monogram"` when there's none.
    private static func source(for team: TeamRef, dark: Bool) -> (image: UIImage?, key: String) {
        let wanted = variant(for: team, dark: dark)
        for candidate in [wanted, LogoVariant.default] {
            if let file = LogoStore.url(for: team, variant: candidate),
               let image = LogoStore.image(for: team, variant: candidate) {
                return (image, sourceKey(of: file))
            }
        }
        if let asset = team.logoAsset, let image = UIImage(named: asset) {
            return (image, "asset:\(asset)")
        }
        return (nil, "monogram")
    }

    /// Fetches the team's crest into `LogoStore` if it isn't there.
    /// Whether one newly arrived.
    static func prefetch(_ team: TeamRef, dark: Bool) async -> Bool {
        let variant = variant(for: team, dark: dark)
        guard LogoStore.url(for: team, variant: variant) == nil else { return false }
        return await LogoStore.prefetched(team, variant: variant)
    }

    /// The crest fitted into the icon's square, centred.
    private static func draw(_ source: UIImage?, scale: CGFloat) -> UIImage {
        let canvas = CGSize(width: size, height: size)
        let format = UIGraphicsImageRendererFormat()
        format.scale = scale
        let image = UIGraphicsImageRenderer(size: canvas, format: format).image { _ in
            guard let source, source.size.width > 0, source.size.height > 0 else { return }
            let ratio = min(canvas.width / source.size.width, canvas.height / source.size.height)
            let fitted = CGSize(width: source.size.width * ratio, height: source.size.height * ratio)
            source.draw(in: CGRect(
                x: (canvas.width - fitted.width) / 2,
                y: (canvas.height - fitted.height) / 2,
                width: fitted.width,
                height: fitted.height
            ))
        }
        return image.withRenderingMode(.alwaysOriginal)
    }

    /// The badge `TeamLogo` draws for a team with no crest, else the
    /// sport's symbol.
    private static func monogram(_ team: TeamRef, scale: CGFloat) -> UIImage? {
        let renderer = ImageRenderer(content: MonogramTeam(team: team, size: size))
        renderer.scale = scale
        return renderer.uiImage
            ?? UIImage(systemName: TeamColors.symbolName(for: team.league.descriptor.kind))
    }
}

/// The crest in a team page's bar against the opaque team colour behind it
/// (B-4). `logoVariant` swaps in the dark crest on a dark bar only when the
/// feed has one, so a crest in the team's own colour, or a light crest on a
/// light bar, can blend into the bar. Such a crest is outlined in the bar's
/// ink (`CrestOutline`); it used to sit on a disc, which read as a badge
/// rather than the team's crest (t_fa6748f4).
@MainActor
enum BarCrest {
    /// Below this contrast between the crest's dominant colour and the bar,
    /// the crest gets its outline. Low on purpose: a crest is artwork with
    /// edges and detail of its own, not text, so only a near match fails.
    nonisolated static let minimumContrast = 2.0

    /// The outline's width, in points: a hairline, enough to draw the
    /// crest's edge without becoming a border.
    static let outlineWidth: CGFloat = 1

    /// Dominant luminances measured so far, by `TabCrest.sourceKey`, so a
    /// changed file is measured again.
    private static let measured: NSCache<NSString, NSNumber> = {
        let cache = NSCache<NSString, NSNumber>()
        cache.countLimit = 100
        return cache
    }()

    /// Whether a crest whose dominant colour has `dominantLuminance` (WCAG
    /// relative luminance, 0 to 1) is too close to the bar's `heroHex` to
    /// read on it. Never for a colour that isn't a hex colour.
    nonisolated static func crestNeedsOutline(dominantLuminance: Double, heroHex: String) -> Bool {
        guard let bar = TeamColors.relativeLuminance(hex: heroHex) else { return false }
        let ratio = (max(dominantLuminance, bar) + 0.05) / (min(dominantLuminance, bar) + 0.05)
        return ratio < minimumContrast
    }

    /// Whether the stored crest `TeamLogo` draws for `team` in `variant`
    /// needs the outline on `heroHex`. No for a crest not stored yet: the
    /// monogram it falls back to is a badge already.
    static func needsOutline(team: TeamRef, variant: LogoVariant, onHex heroHex: String) -> Bool {
        guard let file = LogoStore.url(for: team, variant: variant) else { return false }
        let key = TabCrest.sourceKey(of: file) as NSString
        let luminance: Double
        if let cached = measured.object(forKey: key) {
            luminance = cached.doubleValue
        } else {
            guard let image = LogoStore.image(for: team, variant: variant),
                  let dominant = dominantLuminance(of: image)
            else { return false }
            measured.setObject(NSNumber(value: dominant), forKey: key)
            luminance = dominant
        }
        return crestNeedsOutline(dominantLuminance: luminance, heroHex: heroHex)
    }

    /// The relative luminance of the image's most common shade: its opaque
    /// pixels, sampled on a small grid, sorted into luminance bands, and
    /// the busiest band's mean. `nil` for an image with no opaque pixels.
    nonisolated static func dominantLuminance(of image: UIImage) -> Double? {
        guard let cgImage = image.cgImage else { return nil }
        let side = 24
        var pixels = [UInt8](repeating: 0, count: side * side * 4)
        let drawn = pixels.withUnsafeMutableBytes { buffer -> Bool in
            guard let context = CGContext(
                data: buffer.baseAddress,
                width: side,
                height: side,
                bitsPerComponent: 8,
                bytesPerRow: side * 4,
                space: CGColorSpace(name: CGColorSpace.sRGB) ?? CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return false }
            context.interpolationQuality = .medium
            context.draw(cgImage, in: CGRect(x: 0, y: 0, width: side, height: side))
            return true
        }
        guard drawn else { return nil }

        let bands = 8
        var counts = [Int](repeating: 0, count: bands)
        var sums = [Double](repeating: 0, count: bands)
        for offset in stride(from: 0, to: pixels.count, by: 4) {
            let alpha = Double(pixels[offset + 3]) / 255
            // Edges and shadows are mostly transparent: only the crest.
            guard alpha >= 0.5 else { continue }
            func channel(_ value: UInt8) -> Double {
                // Un-premultiplied, then linearized as WCAG does.
                let c = min(Double(value) / 255 / alpha, 1)
                return c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
            }
            let luminance = 0.2126 * channel(pixels[offset])
                + 0.7152 * channel(pixels[offset + 1])
                + 0.0722 * channel(pixels[offset + 2])
            let band = min(Int(luminance * Double(bands)), bands - 1)
            counts[band] += 1
            sums[band] += luminance
        }
        guard let busiest = counts.indices.max(by: { counts[$0] < counts[$1] }), counts[busiest] > 0 else {
            return nil
        }
        return sums[busiest] / Double(counts[busiest])
    }
}

/// iPad (B-14): on regular width the tab bar can become a sidebar, which
/// lists Home and every favorite rather than a stretched phone bar. Compact width
/// keeps the plain tab bar and its "More" item. Like the bar, it lists
/// teams only: adding teams is in Settings (t_fa6748f4).
private struct HomeSidebar: ViewModifier {
    let isRegularWidth: Bool

    func body(content: Content) -> some View {
        if isRegularWidth {
            content
                .tabViewStyle(.sidebarAdaptable)
        } else {
            content
        }
    }
}

#Preview {
    Home(deepLinkedTeamID: .constant(nil))
}
