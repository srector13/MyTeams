//
//  HomeView.swift
//  myTeams
//
//  Created by Stephen Rector on 10/6/26.
//  Copyright © 2026 Stephen Rector. All rights reserved.
//

import SwiftUI

/// The Home tab, first in the bar and where the app opens (t_0b94af11):
/// every favorite at once. A full-bleed hero that pages across the
/// favorites, the most pressing first — the game under way, the next one,
/// one just played, or the team's record — with a chip per team across its
/// foot (`HomeHeroPager`); then, on the page that rises over it in the
/// selected team's light, the reader's sections in the reader's order
/// (`HomeSectionLayout`): This Week, My Teams, Around Your Leagues, the top
/// performers and the news, and the standings for a reader who wants them.
///
/// Reads what the app already loads (`HomeViewModel`): the scoreboards the
/// app polls for every favorite, the seasons it loaded to know which, the
/// shared standings, poll and leaders stores, and each favorite's news
/// feed — and, for Around Your Leagues, one board a minute per favorite
/// league while a game on it is live, only while Home is on screen.
///
/// Glass is the chrome's alone: the gear over the hero, the hero's chips,
/// the bar once the hero has collapsed, and the tab bar. The sections are
/// opaque cards, tiles and rows on the page.
struct HomeView: View {
    /// The favorites, resolved, in favorites order.
    let teams: [TeamRef]
    /// Opens the team browser, which `Home` presents.
    let addTeams: @MainActor () -> Void
    /// Opens Settings, which `Home` presents so that it outlives the tab.
    let showSettings: @MainActor () -> Void
    /// Opens Search, which `Home` presents over the tabs: at compact
    /// width, where Search has no tab (`HomeTabs.searchIsTab`). `nil`
    /// where it has one.
    let showSearch: (@MainActor () -> Void)?
    /// The pages pushed over Home for teams that aren't followed, opened
    /// from a crest or a row here (`HomeRouting.teamOpened`).
    @Binding var visits: [TeamVisit]
    /// A pushed team's page, which `Home` builds as it does over a
    /// favorite's. `nil` in previews, where nothing is pushed.
    let visitPage: (@MainActor (TeamVisit) -> AnyView)?

    @State private var model = HomeViewModel()

    init(
        teams: [TeamRef],
        addTeams: @escaping @MainActor () -> Void,
        showSettings: @escaping @MainActor () -> Void,
        showSearch: (@MainActor () -> Void)? = nil,
        visits: Binding<[TeamVisit]> = .constant([]),
        visitPage: (@MainActor (TeamVisit) -> AnyView)? = nil
    ) {
        self.teams = teams
        self.addTeams = addTeams
        self.showSettings = showSettings
        self.showSearch = showSearch
        self._visits = visits
        self.visitPage = visitPage
        // Before the sections read their layout: one saved by an earlier
        // build is brought up to this one's, once.
        HomeSectionLayout.migrateStoredLayoutIfNeeded()
    }

    var body: some View {
        NavigationStack(path: $visits) {
            Group {
                if teams.isEmpty {
                    HomeEmptyState(addTeams: addTeams, showSettings: showSettings)
                } else {
                    HomeDashboard(
                        teams: teams,
                        model: model,
                        addTeams: addTeams,
                        showSettings: showSettings,
                        showSearch: showSearch
                    )
                }
            }
            // Never drawn over the hero, which has no title at rest: kept
            // for VoiceOver, the tab and the back stack.
            .navigationTitle("Home")
            .toolbarTitleDisplayMode(.inline)
            .navigationDestination(for: TeamVisit.self) { visit in
                if let visitPage {
                    visitPage(visit)
                }
            }
        }
        // Mounted only while Home's tab is on screen, so it refreshes only
        // then; a change of favorites starts it over.
        .task(id: teams.map(\.id)) { await model.run(teams: teams) }
    }
}

/// Home with no favorites: a fresh install, or every team unfollowed. The
/// way in is here rather than a sheet at launch (t_afe5c297). On the brand
/// theme's faint field, under the plain bar with the standard gear.
private struct HomeEmptyState: View {
    let addTeams: @MainActor () -> Void
    let showSettings: @MainActor () -> Void

    var body: some View {
        ContentUnavailableView {
            Label {
                Text("No Teams Yet")
            } icon: {
                // The brand theme's art, for the scheme on screen.
                BrandLogoMark()
                    .frame(width: BrandLogo.hero)
                    .accessibilityHidden(true)
            }
        } description: {
            Text("Add the teams you follow to see their live games, schedules, scores and news.")
        } actions: {
            Button {
                addTeams()
            } label: {
                Label("Add your first team", systemImage: "plus.circle")
            }
            .buttonStyle(.borderedProminent)
            .accessibilityHint("Find a team by sport, league or name, and follow it.")
            .accessibilityIdentifier("home.addTeams")
        }
        // No identifier on the view itself: on a container that isn't an
        // accessibility element, SwiftUI hands it down to every element
        // inside, replacing the button's "home.addTeams".
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .themeAmbientPage()
        .toolbar {
            // The way to Settings and its alerts from where the app opens.
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showSettings()
                } label: {
                    Label("Settings", systemImage: "gearshape")
                }
                .accessibilityLabel("Settings")
                .accessibilityIdentifier("home.settings")
            }
        }
    }
}

/// A button in Home's bar, the gear to Settings or the glass to Search:
/// glass tinted with the hero's colour while the hero is under it, plain
/// bar glass once the hero has collapsed and the page is. Which, and the
/// colour scheme its glass and glyph are drawn in, follow
/// `HomeScrollState.isCompact` alone, as the bar's background and title
/// do: the bar's own scheme reaches its items late.
private struct HomeBarButton: View {
    let systemImage: String
    let label: String
    let identifier: String
    let scroll: HomeScrollState
    /// The hero's colours as drawn.
    let palette: Theme.HeroPalette
    /// The page's colour scheme, which the collapsed bar is drawn in.
    let pageScheme: ColorScheme
    let action: @MainActor () -> Void

    var body: some View {
        let isCompact = scroll.isCompact
        ChromeButton(
            systemImage: systemImage,
            label: label,
            style: isCompact ? ChromeStyle.bar : ChromeStyle.onTeam(fillHex: palette.fillHex),
            identifier: identifier,
            action: action
        )
        .environment(\.colorScheme, isCompact ? pageScheme : palette.barScheme)
    }
}

/// A league whose full list of games Home is showing, as a sheet's item.
private struct HomeLeagueSelection: Identifiable {
    let league: LeagueID

    var id: String { league.path }
}

/// Home with favorites. The selected team's light is fixed behind
/// everything, from the top of the screen to the hero's foot; the hero
/// scrolls over it, under a bar with nothing in it but the kicker and the
/// gear; then the page rises, rounded in light mode, tinted with the same
/// team's colour where it meets the hero and fading to the plain grouped
/// page beneath. As the hero scrolls away the bar takes over
/// (`HomeHeroBarTitle`).
///
/// On an iPhone the sections are one column; at regular width (an iPad)
/// two, This Week and My Teams on the left, Around Your Leagues and Top
/// Performers on the right, each in the reader's order, with the news full
/// width beneath them, centred no wider than `regularMaxWidth`.
private struct HomeDashboard: View {
    /// The favorites as `HomeView` has them, for the first frame, before
    /// the model has been handed them.
    let teams: [TeamRef]
    let model: HomeViewModel
    let addTeams: @MainActor () -> Void
    let showSettings: @MainActor () -> Void
    /// Opens Search from the bar, where Search has no tab
    /// (`HomeView.showSearch`).
    let showSearch: (@MainActor () -> Void)?

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.containerSize) private var containerSize
    /// Opens a favorite's tab, and a player's sheet on it; absent in
    /// previews.
    @Environment(TeamNavigator.self) private var navigator: TeamNavigator?

    @AppStorage(HomeSectionLayout.storageKey) private var layoutStorage = ""

    // Around Your Leagues' settings (`HomeLeaguesSettings`), shared with
    // Customize Home; the scope is the section header's menu too.
    @AppStorage(HomeLeaguesSettings.scopeKey) private var leaguesScope: HomeLeaguesScope = .today
    @AppStorage(HomeLeaguesSettings.hiddenLeaguesKey) private var leaguesHidden = ""
    @AppStorage(HomeLeaguesSettings.limitKey) private var leaguesLimit: HomeLeaguesGameLimit = .five
    @AppStorage(HomeLeaguesSettings.rankedOnlyKey) private var leaguesRankedOnly = true
    @AppStorage(HomeLeaguesSettings.includesMyTeamsKey) private var leaguesIncludeMine = false

    /// How far the page has scrolled, for the hero's light, its fade and
    /// the bar.
    @State private var scroll = HomeScrollState()
    /// The hero's page: the team it shows, once the reader has picked one.
    @State private var heroPage: TeamRef.ID?
    /// The hero's height in the page, which the light behind it covers.
    @State private var heroHeight: CGFloat = 0
    /// The status bar and the navigation bar, which the light runs under.
    @State private var topInset: CGFloat = 0

    @State private var selectedGame: HomeGameSelection?
    @State private var selectedArticle: HomeHeadline?
    @State private var leagueShowingAll: HomeLeagueSelection?
    @State private var showsCustomize = false
    /// The news feed's team, or `nil` for every favorite's stories.
    @State private var newsFilter: TeamRef.ID?
    /// Whether the news section runs on past its few fresh stories
    /// (`HomeFeed.homeNews`) into the rest: "More News".
    @State private var showsAllNews = false

    /// Where a sheet zooms from: its row, card or button.
    @Namespace private var cardZoom

    private var settings = AdaptiveSettings()

    init(
        teams: [TeamRef],
        model: HomeViewModel,
        addTeams: @escaping @MainActor () -> Void,
        showSettings: @escaping @MainActor () -> Void,
        showSearch: (@MainActor () -> Void)? = nil
    ) {
        self.teams = teams
        self.model = model
        self.addTeams = addTeams
        self.showSettings = showSettings
        self.showSearch = showSearch
    }

    /// The widest the page's two columns run on an iPad.
    static let regularMaxWidth: CGFloat = 1100

    /// The share of the screen the hero keeps to at accessibility text
    /// sizes, and the least a page of it is given on a short screen.
    static let accessibilityHeroShare: CGFloat = 0.55
    static let minimumHeroPageHeight: CGFloat = 200

    /// At accessibility text sizes the rails and grids become vertical
    /// lists, and the hero restacks.
    private var usesStackedLayout: Bool { dynamicTypeSize.isAccessibilitySize }

    private var isRegular: Bool { sizeClass == .regular }

    private var margin: CGFloat { Theme.Layout.screenMargin(sizeClass) }

    private var columnWidth: CGFloat { isRegular ? Self.regularMaxWidth : Theme.readableWidth }

    /// Around Your Leagues' settings as stored.
    private var leaguesSettings: HomeLeaguesSettings {
        HomeLeaguesSettings(
            scope: leaguesScope,
            hiddenLeagues: HomeLeaguesSettings.hiddenLeagues(storage: leaguesHidden),
            limit: leaguesLimit,
            rankedOnly: leaguesRankedOnly,
            includesMyTeams: leaguesIncludeMine
        )
    }

    // MARK: Hero

    /// The hero's pages: the model's, or before it has the favorites a
    /// loading page for each, so the first frame is already in the first
    /// team's colour.
    private var heroEntries: [HomeHeroEntry] {
        guard model.teams.isEmpty else { return model.heroEntries }
        return teams.map { team in
            HomeHeroEntry(
                team: team,
                featured: nil,
                summary: HomeTeamSummary(team: team, header: TeamHeaderSummary(), pollRank: nil, status: .loading)
            )
        }
    }

    /// Each entry with its page's colours: the team's, and where the
    /// opponent's colour is known, its light behind its crest. No second
    /// light at accessibility sizes: the restacked hero has the crests
    /// lower and closer together, where the light would sit behind neither
    /// and the opponent's crest would be judged against a colour that
    /// isn't under it.
    private func slides(for entries: [HomeHeroEntry]) -> [HomeHeroSlide] {
        let intensity = settings.ambientIntensity
        let lightsOpponent = !usesStackedLayout
        return entries.map { entry -> HomeHeroSlide in
            let opponent: TeamRef? = entry.featured.flatMap { model.opponent(in: $0) }
            var opponentHex: String?
            if lightsOpponent, let hex = opponent?.colorHex, !hex.isEmpty {
                opponentHex = hex
            }
            return HomeHeroSlide(
                entry: entry,
                palette: Theme.HeroPalette(
                    fillHex: TeamColors.fillHex(for: entry.team),
                    opponentHex: opponentHex,
                    scheme: colorScheme,
                    intensity: intensity
                ),
                opponent: opponent
            )
        }
    }

    /// The page showing: the one the reader swiped or tapped to, else the
    /// first, which is the most pressing.
    private func selectedSlide(in slides: [HomeHeroSlide]) -> HomeHeroSlide? {
        slides.first { $0.id == heroPage } ?? slides.first
    }

    /// From the top of the screen to where the hero's light ends: the
    /// hero's foot, and in light mode a little further, under the page's
    /// rounded corners.
    private func backdropHeight(for slide: HomeHeroSlide) -> CGFloat {
        // Until the hero has been measured, about where it will end.
        let foot = heroHeight > 0 ? topInset + heroHeight : containerSize.height / 2
        return foot + (slide.palette.isDark ? 0 : Theme.Radius.page)
    }

    /// Where the opponent's light is centred: level with its crest, a
    /// little outside it, which on a phone is just past the screen's edge.
    private func glowAnchor(for slide: HomeHeroSlide) -> UnitPoint? {
        let height = backdropHeight(for: slide)
        guard slide.palette.opponentGlowHex != nil, height > 0, containerSize.width > 0 else { return nil }
        let crest: CGFloat = isRegular ? Theme.Layout.Crest.xxl : Theme.Layout.Crest.xl
        let y = (topInset + HomeHero.topPadding + crest / 2) / height
        let content = isRegular ? min(containerSize.width, HomeHero.regularMaxWidth) : containerSize.width
        let reach = content / containerSize.width
        let x = slide.glowEdge == .leading ? 0.5 - 0.58 * reach : 0.5 + 0.54 * reach
        return UnitPoint(x: x, y: y)
    }

    /// A hero page's height at accessibility text sizes: the hero's share
    /// of the screen less the bar's row above it and the chips under it.
    private func heroPageHeight(slideCount: Int) -> CGFloat? {
        guard usesStackedLayout else { return nil }
        var chrome: CGFloat = Theme.Layout.minimumHitTarget + HomeHero.topPadding + Theme.Grid.x3
        if slideCount > 1 {
            chrome += HomeHero.chipHeight + Theme.Grid.x3
        }
        return max(Self.minimumHeroPageHeight, containerSize.height * Self.accessibilityHeroShare - chrome)
    }

    private func selectTeam(_ id: TeamRef.ID) {
        withAnimation(Theme.Motion.animation(Theme.Motion.stateChange, reduceMotion: settings.reduceMotion)) {
            heroPage = id
        }
    }

    private func openGame(_ featured: HomeFeaturedGame) {
        selectedGame = HomeGameSelection(entry: featured.entry, sourceID: HomeHero.sourceID(for: featured))
    }

    // MARK: Body

    var body: some View {
        let layout = HomeSectionLayout(storage: layoutStorage)
        let entries = heroEntries
        let pages = slides(for: entries)
        if let selected = selectedSlide(in: pages) {
            presenting(
                chrome(
                    screen(layout: layout, entries: entries, slides: pages, selected: selected),
                    selected: selected
                ),
                layout: layout,
                entries: entries
            )
        }
    }

    /// The light, and over it the hero and the page, scrolling.
    private func screen(
        layout: HomeSectionLayout,
        entries: [HomeHeroEntry],
        slides: [HomeHeroSlide],
        selected: HomeHeroSlide
    ) -> some View {
        ZStack(alignment: .top) {
            // The hero's light. It never scrolls: the page covers it.
            HomeHeroBackdrop(
                slide: selected,
                glowAnchor: glowAnchor(for: selected),
                height: backdropHeight(for: selected),
                scroll: scroll,
                reduceMotion: settings.reduceMotion,
                breathes: selected.entry.kind == .live && Theme.ambientMoves(
                    reduceTransparency: settings.reduceTransparency,
                    reduceMotion: settings.reduceMotion,
                    lowPower: settings.lowPower
                )
            )
            // Drawn past the page's frame, never sized past it, as on a
            // team's page (`TeamPageBody`): a hero taller than the screen
            // must not push the page up under the bar.
            .frame(minHeight: 0, maxHeight: .infinity, alignment: .top)

            ScrollView(.vertical) {
                VStack(spacing: 0) {
                    HomeHeroFade(scroll: scroll) {
                        HomeHeroPager(
                            slides: slides,
                            selected: selected,
                            page: $heroPage,
                            now: model.now,
                            pageHeight: heroPageHeight(slideCount: slides.count),
                            showsEyebrow: usesStackedLayout,
                            zoomNamespace: cardZoom,
                            select: { id in selectTeam(id) },
                            openGame: { featured in openGame(featured) }
                        )
                    }
                    .onGeometryChange(for: CGFloat.self) { proxy in
                        proxy.size.height
                    } action: { height in
                        heroHeight = height
                    }

                    page(layout, entries: entries, selected: selected)
                }
            }
            .scrollIndicators(.hidden)
            // Pull to refresh: the news, whatever its age, any season that
            // failed, and the tables (C-1).
            .refreshable { [model] in
                await model.refreshAll()
            }
            // The page scrolls under the tab bar and, once the hero has
            // gone, under the bar: softened at both.
            .scrollEdgeEffectStyle(.soft, for: [.top, .bottom])
            .onScrollGeometryChange(for: CGFloat.self) { geometry in
                geometry.contentOffset.y + geometry.contentInsets.top
            } action: { _, offset in
                scroll.update(
                    offset: offset,
                    heroHeight: topInset + heroHeight,
                    barHeight: topInset,
                    reduceMotion: settings.reduceMotion
                )
            }
            .accessibilityIdentifier("home.page")
        }
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.safeAreaInsets.top
        } action: { inset in
            topInset = inset
        }
        // The hero changing height moves where it collapses, scroll or no
        // scroll.
        .onChange(of: topInset + heroHeight) { _, _ in
            scroll.remeasure(
                heroHeight: topInset + heroHeight,
                barHeight: topInset,
                reduceMotion: settings.reduceMotion
            )
        }
        // The grouped page behind the light, showing past the foot of the
        // page and under the tab bar.
        .background(Theme.Surface.content)
    }

    /// The bar over the hero: nothing behind it at rest but the hero's
    /// light, the kicker and the gear in the hero's ink; the system's bar,
    /// with the game's one fact, once the hero has collapsed. Opaque then
    /// under Reduce Transparency. The background and scheme here, and the
    /// title's and the gear's own, all switch on `scroll.isCompact`.
    private func chrome<Screen: View>(_ screen: Screen, selected: HomeHeroSlide) -> some View {
        let isCompact = scroll.isCompact
        let background: AnyShapeStyle
        if !isCompact {
            // Clear, but there: the bar's colour scheme only holds over a
            // background that is.
            background = AnyShapeStyle(Color.clear)
        } else if settings.reduceTransparency {
            background = AnyShapeStyle(Theme.Surface.contentCard)
        } else {
            background = AnyShapeStyle(Material.bar)
        }
        let scheme: ColorScheme? = isCompact ? nil : selected.palette.barScheme
        return screen
            .toolbar {
                ToolbarItem(placement: .principal) {
                    HomeHeroBarTitle(
                        slide: selected,
                        scroll: scroll,
                        pageScheme: colorScheme,
                        now: model.now,
                        showsEyebrow: !usesStackedLayout,
                        reduceMotion: settings.reduceMotion,
                        openGame: { featured in openGame(featured) }
                    )
                }
                // A title, not a button: no glass behind it.
                .sharedBackgroundVisibility(.hidden)

                // The way to Settings and its alerts from where the app
                // opens, as a team page has it (A-5).
                ToolbarItem(placement: .topBarTrailing) {
                    HomeBarButton(
                        systemImage: "gearshape",
                        label: "Settings",
                        identifier: "home.settings",
                        scroll: scroll,
                        palette: selected.palette,
                        pageScheme: colorScheme,
                        action: showSettings
                    )
                }
                // The button draws its own glass, tinted for the hero.
                .sharedBackgroundVisibility(.hidden)

                // Search, where it has no tab: across the bar from the
                // gear, so the title between them stays centred.
                if let showSearch {
                    ToolbarItem(placement: .topBarLeading) {
                        HomeBarButton(
                            systemImage: "magnifyingglass",
                            label: "Search",
                            identifier: "home.search",
                            scroll: scroll,
                            palette: selected.palette,
                            pageScheme: colorScheme,
                            action: showSearch
                        )
                    }
                    .sharedBackgroundVisibility(.hidden)
                }
            }
            .toolbarBackground(background, for: .navigationBar)
            .toolbarBackgroundVisibility(.visible, for: .navigationBar)
            .toolbarColorScheme(scheme, for: .navigationBar)
    }

    /// The sheets Home presents, and what it asks of its model as its
    /// settings and its hero change.
    private func presenting<Screen: View>(
        _ screen: Screen,
        layout: HomeSectionLayout,
        entries: [HomeHeroEntry]
    ) -> some View {
        let leaguesConfiguration = HomeLeaguesConfiguration(
            settings: leaguesSettings,
            isShown: layout.visible.contains(.leagues)
        )
        // The games whose opponents the hero would light.
        let heroGames: [String] = entries.compactMap { $0.featured?.id }
        return screen
            .sheet(item: $selectedGame) { selection in
                GameDetailView(game: selection.entry.game, team: selection.entry.team)
                    .teamLinksCloseSheet()
                    .zoomTransition(sourceID: selection.sourceID, in: cardZoom)
            }
            .sheet(item: $selectedArticle) { headline in
                NewsDetailView(article: headline.article, color: headline.team.color)
                    .zoomTransition(sourceID: headline.id, in: cardZoom)
            }
            .sheet(item: $leagueShowingAll) { selection in
                HomeLeagueGamesSheet(league: selection.league, model: model)
                    .teamLinksCloseSheet()
            }
            .sheet(isPresented: $showsCustomize) {
                HomeCustomizeSheet()
            }
            // Around Your Leagues fetches what a change of its settings
            // calls for at once, not at the next minute.
            .task(id: leaguesConfiguration) { [model] in
                await model.configureLeagues(leaguesConfiguration)
            }
            .task(id: heroGames) { [model] in
                await model.resolveOpponents(in: entries)
            }
            // A league no favorite plays in any more forgets it was
            // switched off, so following a team there again shows it.
            .onChange(of: FavoritesStore.shared.teamIDs, initial: true) { _, ids in
                let leagues = HomeLeaguesSettings.favoriteLeagues(teamIDs: ids)
                if let pruned = HomeLeaguesSettings.pruned(storage: leaguesHidden, favoriteLeagues: leagues) {
                    leaguesHidden = pruned
                }
            }
    }

    // MARK: Page

    /// The page under the hero: the reader's sections, in one column or,
    /// on an iPad, two — the week and the teams on the left, the leagues
    /// and the leaders on the right — with the news full width beneath
    /// both; then Customize Home.
    private func page(_ layout: HomeSectionLayout, entries: [HomeHeroEntry], selected: HomeHeroSlide) -> some View {
        let visible = layout.visible
        let leading = visible.filter { $0.regularColumn == .leading }
        let trailing = visible.filter { $0.regularColumn == .trailing }
        let below = visible.filter { $0.regularColumn == .fullWidth }
        let splits = isRegular && !leading.isEmpty && !trailing.isEmpty
        return VStack(spacing: Theme.Layout.sectionGap) {
            if splits {
                HStack(alignment: .top, spacing: Theme.Layout.sectionGap) {
                    // A rail in a column ends at the column's edge.
                    column(leading, entries: entries, railMargin: 0)
                    column(trailing, entries: entries, railMargin: 0)
                }
                if !below.isEmpty {
                    column(below, entries: entries, railMargin: margin)
                }
            } else {
                column(visible, entries: entries, railMargin: margin)
            }

            customizeButton
        }
        .padding(.horizontal, margin)
        .padding(.top, Theme.Grid.x2)
        .padding(.bottom, Theme.Layout.tabBarClearance)
        // A readable column on an iPhone's width and an iPad's, centred on
        // the page, which stays full-bleed (B-14).
        .readableContentWidth(columnWidth)
        // At least a screen tall, so a page still loading covers the
        // hero's light rather than leaving it showing beneath a short page.
        .frame(maxWidth: .infinity, minHeight: containerSize.height, alignment: .top)
        .ambientPage(fillHex: selected.palette.teamFillHex)
    }

    private func column(_ kinds: [HomeSectionKind], entries: [HomeHeroEntry], railMargin: CGFloat) -> some View {
        VStack(spacing: Theme.Layout.sectionGap) {
            ForEach(kinds) { kind in
                sectionView(kind, entries: entries, railMargin: railMargin)
            }
        }
        .frame(maxWidth: .infinity, alignment: .top)
    }

    @ViewBuilder
    private func sectionView(_ kind: HomeSectionKind, entries: [HomeHeroEntry], railMargin: CGFloat) -> some View {
        switch kind {
        case .week: weekSection
        case .myTeams: myTeamsSection(entries)
        case .leagues: leaguesSection(railMargin: railMargin)
        case .performers: performersSection(railMargin: railMargin)
        case .news: newsSection(railMargin: railMargin)
        case .standings: standingsSection
        }
    }

    /// The way to Home's layout, quiet at the page's foot: the same
    /// settings are under Settings' Home row.
    private var customizeButton: some View {
        Button {
            showsCustomize = true
        } label: {
            Text("Customize Home")
                .font(Theme.Typography.label)
                .foregroundStyle(Theme.Palette.metadata)
                .frame(minWidth: Theme.Layout.minimumHitTarget, minHeight: Theme.Layout.minimumHitTarget)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity)
        .accessibilityHint("Show, hide and reorder Home's sections.")
        .accessibilityIdentifier("home.customize")
    }

    /// A section on the page: its header, then `content`, a container to
    /// VoiceOver and the UI tests under `identifier`.
    private func section<Accessory: View, Content: View>(
        _ kind: HomeSectionKind,
        identifier: String,
        @ViewBuilder accessory: () -> Accessory,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: Theme.Layout.headerToContent) {
            PageSectionHeader(kind.title, accessory: accessory)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(identifier)
    }

    /// One line of metadata text in a section with nothing to show.
    private func statusLine(_ text: String, identifier: String) -> some View {
        Text(text)
            .font(Theme.Typography.summary)
            .foregroundStyle(Theme.Palette.metadata)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, minHeight: Theme.Layout.Row.single, alignment: .leading)
            .accessibilityIdentifier(identifier)
    }

    // MARK: This Week

    /// The favorites' games from today through the next seven days, one
    /// row each on one card, soonest first, each opening its game's sheet
    /// (`HomeFeed.agenda`); placeholder rows while the seasons load; one
    /// line when the week has none.
    private var weekSection: some View {
        let games = model.agenda
        return section(.week, identifier: "home.section.week") {
            EmptyView()
        } content: {
            Group {
                if !games.isEmpty {
                    VStack(spacing: 0) {
                        ForEach(Array(games.enumerated()), id: \.element.id) { index, entry in
                            agendaRow(entry, isLast: index == games.count - 1)
                        }
                    }
                } else if model.seasonsLoading {
                    HomeAgendaPlaceholder()
                } else {
                    // A team between seasons has nothing this week.
                    statusLine("No games this week", identifier: "home.week.empty")
                }
            }
            .padding(.horizontal, Theme.Layout.cardPadding)
            .padding(.vertical, Theme.Grid.x1)
            .frame(maxWidth: .infinity)
            .contentCard()
        }
    }

    private func agendaRow(_ entry: HomeGame, isLast: Bool) -> some View {
        let liveScore = model.liveScore(for: entry.game, team: entry.team)
        let content = HomeFeed.agendaRow(for: entry, liveScore: liveScore, now: model.now)
        let sourceID = "week|\(entry.id)"
        let descriptor = entry.team.league.descriptor
        let summary = entry.game.accessibilitySummary(
            drawLabel: descriptor.drawLabel,
            liveScore: liveScore,
            league: descriptor
        )
        return HomeAgendaRow(
            entry: entry,
            content: content,
            now: model.now,
            isLast: isLast,
            spokenLabel: "\(entry.team.shortName): \(summary)",
            action: { selectedGame = HomeGameSelection(entry: entry, sourceID: sourceID) }
        )
        .zoomSource(id: sourceID, in: cardZoom)
        .accessibilityHint("Opens the game.")
    }

    // MARK: My Teams

    /// A tile per favorite (`HomeTeamTile`), two across, in the hero's
    /// order, each opening its team's tab; one across at accessibility
    /// sizes. "Edit" opens the browser, to follow or unfollow teams.
    private func myTeamsSection(_ entries: [HomeHeroEntry]) -> some View {
        let summaries = entries.map(\.summary)
        return section(.myTeams, identifier: "home.section.myTeams") {
            HeaderLink("Edit", showsChevron: false, identifier: "home.myTeams.edit") {
                addTeams()
            }
            .accessibilityLabel("Edit teams")
        } content: {
            if usesStackedLayout {
                VStack(spacing: Theme.Layout.cardGap) {
                    ForEach(summaries) { summary in
                        teamTile(summary)
                    }
                }
            } else {
                teamGrid(summaries)
            }
        }
    }

    /// The tiles in two equal columns. Not lazy: there are only as many as
    /// the reader follows, and each stays in the page for VoiceOver and the
    /// UI tests wherever it has scrolled to.
    private func teamGrid(_ summaries: [HomeTeamSummary]) -> some View {
        Grid(
            alignment: .topLeading,
            horizontalSpacing: Theme.Layout.cardGap,
            verticalSpacing: Theme.Layout.cardGap
        ) {
            ForEach(Array(stride(from: 0, to: summaries.count, by: 2)), id: \.self) { start in
                GridRow(alignment: .top) {
                    ForEach(summaries[start..<min(start + 2, summaries.count)]) { summary in
                        teamTile(summary)
                    }
                    if start + 1 >= summaries.count {
                        // An odd tile out keeps its column's width.
                        Color.clear
                            .gridCellUnsizedAxes(.vertical)
                    }
                }
            }
        }
    }

    private func teamTile(_ summary: HomeTeamSummary) -> some View {
        HomeTeamTile(summary: summary) {
            navigator?.open(summary.team)
        }
    }

    // MARK: Around Your Leagues

    /// The other games in the favorites' leagues (`HomeViewModel
    /// .leagueBlocks`): per league a label ("NFL · 3 live") and a rail of
    /// score cards, live first, then to come, then results, capped at the
    /// reader's games per league with "All 11" opening the league's full
    /// list; placeholder cards while a board loads, an error with a retry;
    /// then one line naming the leagues with nothing on. Today or This Week
    /// from the header's menu. Not drawn at all once every board has
    /// answered with nothing.
    @ViewBuilder
    private func leaguesSection(railMargin: CGFloat) -> some View {
        let parts = HomeFeed.partitionLeagueBlocks(model.leagueBlocks)
        if HomeFeed.leaguesSectionShows(model.leagueBlocks) {
            section(.leagues, identifier: "home.section.leagues") {
                leaguesScopeMenu
            } content: {
                VStack(alignment: .leading, spacing: Theme.Layout.groupGap) {
                    ForEach(parts.shown) { block in
                        leagueGroup(block, railMargin: railMargin)
                    }
                    if !parts.quiet.isEmpty {
                        // Leagues with nothing on, named once rather than
                        // a label each saying so.
                        Text(leaguesQuietText(parts.quiet))
                            .font(Theme.Typography.metadata)
                            .foregroundStyle(Theme.Palette.metadata)
                            .fixedSize(horizontal: false, vertical: true)
                            .padding(.top, Theme.Grid.x1)
                            .accessibilityIdentifier("home.leagues.quiet")
                    }
                }
            }
        }
    }

    /// Today or This Week, stored as Customize Home's Show is: a small
    /// opaque menu in the header, which says the scope it's on.
    private var leaguesScopeMenu: some View {
        Menu {
            Picker("Show", selection: $leaguesScope) {
                ForEach(HomeLeaguesScope.allCases) { scope in
                    Text(scope.title).tag(scope)
                }
            }
        } label: {
            HeaderControlLabel(leaguesScope.title)
        }
        .accessibilityLabel("Show games from")
        .accessibilityValue(leaguesScope.title)
        .accessibilityIdentifier("home.leagues.scope")
    }

    /// One league: its label, then its games' rail, or what stands in for
    /// it.
    private func leagueGroup(_ block: HomeLeagueBlock, railMargin: CGFloat) -> some View {
        let capped = HomeFeed.cappedLeagueGames(block.games, limit: leaguesLimit, expanded: false)
        let path = block.league.path
        return VStack(alignment: .leading, spacing: 0) {
            GroupHeader(block.title, detail: HomeFeed.leagueSummary(block.games)) {
                if capped.hiddenCount > 0 {
                    HeaderLink("All \(block.games.count)", identifier: "home.leagues.all.\(path)") {
                        leagueShowingAll = HomeLeagueSelection(league: block.league)
                    }
                    .accessibilityLabel("All \(block.games.count) \(block.title) games")
                }
            }

            if !block.games.isEmpty {
                leagueGames(capped.shown, railMargin: railMargin)
            } else if block.state == .loading {
                ScoreCardRail(margin: railMargin) {
                    ForEach(0..<3, id: \.self) { _ in
                        HomeLeagueScoreCardPlaceholder()
                    }
                }
                .scrollDisabled(true)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("Loading"))
            } else if block.state == .failed {
                leagueFailure(block)
            } else {
                statusLine(leaguesEmptyText(block), identifier: "home.leagues.empty.\(path)")
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("home.leagues.league.\(path)")
    }

    /// A league's games side by side, or one under another at
    /// accessibility sizes, where a card's text needs the row's width.
    @ViewBuilder
    private func leagueGames(_ games: [HomeLeagueGame], railMargin: CGFloat) -> some View {
        if usesStackedLayout {
            VStack(spacing: 0) {
                ForEach(Array(games.enumerated()), id: \.element.id) { index, entry in
                    leagueRowButton(entry, isLast: index == games.count - 1)
                }
            }
            .padding(.horizontal, Theme.Layout.cardPadding)
            .padding(.vertical, Theme.Grid.x1)
            .contentCard()
        } else {
            ScoreCardRail(margin: railMargin) {
                ForEach(games) { entry in
                    leagueCard(entry)
                }
            }
        }
    }

    /// A league game's card as a button that opens its game sheet, as This
    /// Week's rows do, its teams' pages a long press away.
    private func leagueCard(_ entry: HomeLeagueGame) -> some View {
        let sourceID = "leagues|\(entry.id)"
        return HomeLeagueScoreCard(entry: entry, now: model.now) {
            selectedGame = HomeGameSelection(entry: model.sheetEntry(for: entry), sourceID: sourceID)
        }
        .zoomSource(id: sourceID, in: cardZoom)
        .contextMenu {
            leagueTeamsMenu(entry)
        }
    }

    private func leagueRowButton(_ entry: HomeLeagueGame, isLast: Bool) -> some View {
        let sourceID = "leagues|\(entry.id)"
        return Button {
            selectedGame = HomeGameSelection(entry: model.sheetEntry(for: entry), sourceID: sourceID)
        } label: {
            HomeLeagueGameRow(entry: entry, now: model.now, showsDivider: !isLast)
        }
        .buttonStyle(.plain)
        .zoomSource(id: sourceID, in: cardZoom)
        .accessibilityLabel(entry.accessibilityLabel(now: model.now))
        .accessibilityHint("Opens the game.")
        .accessibilityIdentifier("home.leagues.game.\(entry.id)")
        .contextMenu {
            leagueTeamsMenu(entry)
        }
    }

    /// The two teams of a league game, each opening its page.
    @ViewBuilder
    private func leagueTeamsMenu(_ entry: HomeLeagueGame) -> some View {
        if let navigator {
            ForEach([entry.awayTeam, entry.homeTeam]) { team in
                Button {
                    navigator.open(teamID: team.id)
                } label: {
                    Label(team.shortName, systemImage: "person.3")
                }
            }
        }
    }

    /// A board that couldn't be loaded: what failed, and the way to ask
    /// again.
    private func leagueFailure(_ block: HomeLeagueBlock) -> some View {
        HStack(spacing: Theme.Grid.x1) {
            Text("Couldn't load \(block.title) games")
                .font(Theme.Typography.summary)
                .foregroundStyle(Theme.Palette.metadata)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button("Retry") {
                Task { [model] in
                    await model.retryLeagueBoards()
                }
            }
            .buttonStyle(.bordered)
            .accessibilityIdentifier("home.leagues.retry.\(block.league.path)")
        }
        .padding(.horizontal, Theme.Layout.cardPadding)
        .padding(.vertical, Theme.Grid.x1)
        .frame(minHeight: Theme.Layout.Row.double)
        .background(Theme.Surface.contentCard, in: Theme.Radius.innerShape)
    }

    /// "No games today: MLB · Top 25 NCAA Men's Basketball".
    private func leaguesQuietText(_ quiet: [HomeLeagueBlock]) -> String {
        let when = leaguesScope == .today ? "today" : "this week"
        let names = quiet.map { block in
            (leaguesSettings.ranksOnly(block.league) ? "Top 25 " : "") + block.title
        }
        return "No games \(when): " + names.joined(separator: " · ")
    }

    /// "No Premier League games today", "No Top 25 NCAA Football games
    /// this week".
    private func leaguesEmptyText(_ block: HomeLeagueBlock) -> String {
        let ranked = leaguesSettings.ranksOnly(block.league) ? "Top 25 " : ""
        let when = leaguesScope == .today ? "today" : "this week"
        return "No \(ranked)\(block.title) games \(when)"
    }

    // MARK: Top Performers

    /// Each favorite's leader on its first board (`HomePerformerCard`), on
    /// a rail, opening their player sheet on the favorite's page, as a
    /// team page's leader cards do; one under another at accessibility
    /// sizes; placeholders while the leaders load.
    @ViewBuilder
    private func performersSection(railMargin: CGFloat) -> some View {
        let performers = model.performers
        if !performers.isEmpty || model.tablesState == .loading {
            section(.performers, identifier: "home.section.performers") {
                EmptyView()
            } content: {
                if performers.isEmpty {
                    PerformerRail(margin: railMargin) {
                        ForEach(0..<3, id: \.self) { _ in
                            HomePerformerCardPlaceholder()
                        }
                    }
                    .scrollDisabled(true)
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text("Loading"))
                } else if usesStackedLayout {
                    VStack(spacing: Theme.Layout.groupGap) {
                        ForEach(performers) { performer in
                            performerCard(performer, fillsWidth: true)
                        }
                    }
                } else {
                    PerformerRail(margin: railMargin) {
                        ForEach(performers) { performer in
                            performerCard(performer, fillsWidth: false)
                        }
                    }
                }
            }
        }
    }

    private func performerCard(_ performer: HomePerformer, fillsWidth: Bool) -> some View {
        HomePerformerCard(performer: performer, fillsWidth: fillsWidth) {
            let athleteID = performer.row.leader.athleteID
            navigator?.open(performer.team, playerID: athleteID.isEmpty ? nil : athleteID)
        }
    }

    // MARK: News

    /// The news as the section draws it: the filter's team, if one is
    /// picked, and the stories shown and held back (`HomeFeed.homeNews`).
    private var newsSelection: (filterTeam: TeamRef?, feed: [HomeHeadline], selection: HomeNewsSelection) {
        let all = model.headlines
        let filterTeam = newsFilter.flatMap { id in model.teams.first { $0.id == id } }
        let feed = filterTeam.map { HomeFeed.headlines(all, about: $0) } ?? all
        return (filterTeam: filterTeam, feed: feed, selection: HomeFeed.homeNews(feed, now: model.now))
    }

    /// The favorites' news, on the page itself: with more than one
    /// favorite, a chip for each to narrow it; then up to five stories from
    /// the last three days, dealt in turn across the favorites, the first
    /// as a photo with its headline on it, the rest as rows. The others
    /// wait behind More News beneath, and show here once it's tapped.
    private func newsSection(railMargin: CGFloat) -> some View {
        let news = newsSelection
        return section(.news, identifier: "home.section.news") {
            EmptyView()
        } content: {
            if model.teams.count > 1 && !model.headlines.isEmpty {
                newsFilters(selected: news.filterTeam, railMargin: railMargin)
            }

            if !news.feed.isEmpty {
                newsStories(news.selection, showsTeam: news.filterTeam == nil)
            } else if let filterTeam = news.filterTeam {
                statusLine("No stories about the \(filterTeam.shortName) right now.", identifier: "home.news.filterEmpty")
            } else {
                newsStatus
            }
        }
    }

    /// "All", then a chip per favorite, the picked one inverted, scrolling
    /// off the page's edge.
    private func newsFilters(selected: TeamRef?, railMargin: CGFloat) -> some View {
        FilterChipRow(margin: railMargin) {
            FilterChip("All", isSelected: selected == nil, identifier: "home.news.filter.all") {
                newsFilter = nil
            }
            ForEach(model.teams) { team in
                FilterChip(
                    TeamTags.name(team.shortName, tag: TeamTags.tags(for: model.teams)[team.id]),
                    isSelected: selected?.id == team.id,
                    identifier: "home.news.filter.\(team.id)"
                ) {
                    newsFilter = team.id
                }
            }
        }
    }

    /// The lead story, the rows after it, the rest once More News is open,
    /// and More News itself.
    private func newsStories(_ selection: HomeNewsSelection, showsTeam: Bool) -> some View {
        let shown = selection.shown
        return VStack(alignment: .leading, spacing: 0) {
            if let lead = shown.first {
                newsLead(lead, showsTeam: showsTeam)
            }
            ForEach(shown.dropFirst()) { headline in
                newsRow(headline, showsTeam: showsTeam)
            }

            if showsAllNews {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(selection.more) { headline in
                        newsRow(headline, showsTeam: showsTeam)
                    }
                }
            } else if selection.holdsOlderStories {
                Text(shown.isEmpty
                    ? "Nothing new in the last three days. Older stories are in More News."
                    : "Older stories are in More News.")
                    .font(Theme.Typography.metadata)
                    .foregroundStyle(Theme.Palette.metadata)
                    .padding(.top, Theme.Grid.x2)
                    .accessibilityIdentifier("home.news.older")
            }

            if !selection.more.isEmpty {
                HeaderLink(
                    showsAllNews ? "Show Fewer Stories" : "More News (\(selection.more.count))",
                    showsChevron: !showsAllNews,
                    identifier: "home.news.more"
                ) {
                    withAnimation(Theme.Motion.animation(Theme.Motion.stateChange, reduceMotion: settings.reduceMotion)) {
                        showsAllNews.toggle()
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.top, Theme.Grid.x1)
            }
        }
    }

    private func newsLead(_ headline: HomeHeadline, showsTeam: Bool) -> some View {
        NewsLeadCard(
            headline: headline.article.title,
            imageURL: headline.article.urlToImage,
            identifier: "home.news.row",
            action: { selectedArticle = headline }
        ) {
            HomeNewsByline(headline: headline, showsTeam: showsTeam, color: Color.white)
        }
        .zoomSource(id: headline.id, in: cardZoom)
        .contextMenu {
            newsTeamsMenu(headline)
        }
    }

    private func newsRow(_ headline: HomeHeadline, showsTeam: Bool) -> some View {
        NewsStoryRow(
            headline: headline.article.title,
            imageURL: headline.article.urlToImage,
            identifier: "home.news.row",
            action: { selectedArticle = headline }
        ) {
            HomeNewsByline(headline: headline, showsTeam: showsTeam, color: nil)
        }
        .zoomSource(id: headline.id, in: cardZoom)
        .contextMenu {
            newsTeamsMenu(headline)
        }
    }

    /// The teams a story is about, each opening its page, as on a team
    /// page's news (t_8d15e070).
    @ViewBuilder
    private func newsTeamsMenu(_ headline: HomeHeadline) -> some View {
        if let navigator {
            ForEach(headline.article.teams) { team in
                Button {
                    navigator.open(teamID: TeamRef.id(league: headline.team.league, espnID: team.espnID))
                } label: {
                    Label(team.name, systemImage: "person.3")
                }
            }
        }
    }

    /// What an empty feed shows, as a team page's news does: placeholder
    /// rows while the feeds load, one line once they have answered with
    /// nothing, or an error with a retry.
    @ViewBuilder
    private var newsStatus: some View {
        switch model.headlinesState {
        case .loading:
            VStack(spacing: Theme.Layout.cardGap) {
                ForEach(0..<3, id: \.self) { _ in
                    LoadingNewsView()
                }
            }
        case .loaded:
            statusLine("No news right now.", identifier: "home.news.empty")
        case .failed:
            HStack(spacing: Theme.Grid.x1) {
                statusLine("Couldn't load the news", identifier: "home.news.failed")
                Button("Retry") {
                    Task { [model] in
                        await model.reloadNews()
                    }
                }
                .buttonStyle(.bordered)
                .accessibilityIdentifier("home.news.retry")
            }
        }
    }

    // MARK: Standings

    /// Each favorite's slice of its table (`HomeStandingsCard`), a card
    /// each, opening its team's tab; skeletons while the tables load;
    /// nothing once they have, if no table holds a favorite. Off unless the
    /// reader switches it on in Customize Home.
    @ViewBuilder
    private var standingsSection: some View {
        let slices = model.standingsSlices
        if !slices.isEmpty || model.tablesState == .loading {
            section(.standings, identifier: "home.section.standings") {
                EmptyView()
            } content: {
                VStack(spacing: Theme.Layout.cardGap) {
                    if slices.isEmpty {
                        HomeStandingsCardPlaceholder()
                    } else {
                        ForEach(slices) { slice in
                            standingsButton(slice)
                        }
                    }
                }
            }
        }
    }

    private func standingsButton(_ slice: HomeStandingsSlice) -> some View {
        Button {
            navigator?.open(slice.team)
        } label: {
            HomeStandingsCard(slice: slice)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(slice.accessibilityLabel)
        .accessibilityHint("Opens the team's page.")
        .accessibilityIdentifier("home.standings.\(slice.team.id)")
    }
}

// MARK: - News

/// A story's source line on Home: the favorite it came from, as its crest
/// and name, then the outlet and the story's age — "Chiefs · ESPN · 3
/// hours ago". The team is left off once the news is narrowed to one.
private struct HomeNewsByline: View {
    let headline: HomeHeadline
    let showsTeam: Bool
    /// White on the lead story's photo; the metadata grey otherwise.
    let color: Color?

    @Environment(\.teamTags) private var teamTags

    var body: some View {
        let article = headline.article
        let detail = "\(article.source) · \(article.publishedAt.formatted(.relative(presentation: .named)))"
        if showsTeam {
            CrestByline(team: TeamTags.name(headline.team.shortName, tag: teamTags[headline.team.id]), detail: detail, color: color) { size in
                TeamLogo(team: headline.team, size: size)
            }
        } else {
            PlainByline(detail, color: color)
        }
    }
}

#Preview("No teams") {
    HomeView(teams: [], addTeams: {}, showSettings: {})
}

#Preview("Bundled teams") {
    HomeView(
        teams: [
            TeamCatalog.seeded(league: .mensCollegeBasketball, espnID: "2305")!,
            TeamCatalog.seeded(league: .nfl, espnID: "12")!,
        ],
        addTeams: {},
        showSettings: {}
    )
}
