//
//  HomeHero.swift
//  myTeams
//
//  Created by Stephen Rector on 10/16/26.
//  Copyright © 2026 Stephen Rector. All rights reserved.
//

import SwiftUI

// The top of Home: a full-bleed hero that pages across the reader's
// favorites, one page each (`HomeHeroEntry`) — the game under way, the next
// one, one just played, or, with none of those, the team's record — over
// the selected team's light (`HomeHeroBackdrop`), with a rail of chips
// across its foot to pick a team by. As the page scrolls the hero gives
// way to the bar, which keeps its one fact (`HomeHeroBarTitle`).

/// Names and sizes the hero's pieces share.
enum HomeHero {
    /// The zoom source a featured game's sheet opens from.
    static func sourceID(for featured: HomeFeaturedGame) -> String {
        "hero|\(featured.id)"
    }

    /// The widest a page's matchup runs at regular width, so the crests
    /// stay within reach of the figure between them.
    static let regularMaxWidth: CGFloat = Theme.readableWidth

    /// The top of a page to its crests' row.
    static let topPadding: CGFloat = Theme.Grid.x1

    /// A chip's height at the default text size, which the rail keeps at
    /// accessibility sizes.
    static let chipHeight: CGFloat = 80

    /// How far Home's clock is from the device's: nothing, unless a UI test
    /// pinned Home's well away from it (`HomeViewModel.launchNowKey`), when
    /// a countdown runs from Home's moment rather than the device's. Home's
    /// own clock trails the device's by up to a minute, which isn't skew.
    static func clockSkew(now: Date) -> TimeInterval {
        let skew = now.timeIntervalSinceNow
        return abs(skew) > 120 ? skew : 0
    }
}

/// One page of the hero as it is drawn: the favorite's entry, the colours
/// of its page, and its opponent where the app knows the team.
struct HomeHeroSlide: Identifiable, Equatable {
    let entry: HomeHeroEntry
    let palette: Theme.HeroPalette
    /// The opponent in the page's game, for its abbreviation in the bar.
    let opponent: TeamRef?

    var id: TeamRef.ID { entry.id }

    /// The side of the page the opponent's crest, and so its light, is on:
    /// away leads, home trails.
    var glowEdge: HorizontalEdge {
        (entry.featured?.favoriteIsHome ?? false) ? .leading : .trailing
    }
}

/// How far Home has scrolled, as the pieces that follow it read it: the
/// hero's light, its fading content and the bar. Kept apart from the
/// page's own state so a scroll redraws those few views and not the page.
@MainActor
@Observable
final class HomeScrollState {
    /// How far the hero has collapsed: 0 at rest, 1 once the page under it
    /// reaches the bar (`Theme.heroCollapseProgress`), in hundredths.
    private(set) var progress: CGFloat = 0
    /// How far the page is pulled down past its top, in points.
    private(set) var pull: CGFloat = 0
    /// Whether the bar has taken over from the hero: its compact title is
    /// showing, on the system's bar rather than the team's colour.
    private(set) var isCompact = false
    /// The offset last taken, for working the rest out again when the
    /// hero's height changes under a page that isn't moving.
    @ObservationIgnored private var offset: CGFloat = 0

    /// `update` again at the offset last taken: the hero has changed
    /// height (another team's page, a rotation) without a scroll to say so.
    func remeasure(heroHeight: CGFloat, barHeight: CGFloat, reduceMotion: Bool) {
        update(offset: offset, heroHeight: heroHeight, barHeight: barHeight, reduceMotion: reduceMotion)
    }

    /// Takes the scroll view's offset from its resting place. Each value is
    /// written only when it changes, so a view reading one is not redrawn
    /// for another.
    func update(offset: CGFloat, heroHeight: CGFloat, barHeight: CGFloat, reduceMotion: Bool) {
        self.offset = offset
        let raw = Theme.heroCollapseProgress(offset: offset, heroHeight: heroHeight, barHeight: barHeight)
        let stepped = (raw * 100).rounded() / 100
        if stepped != progress {
            progress = stepped
        }
        let pulled = max(0, -offset).rounded()
        if pulled != pull {
            pull = pulled
        }
        let compact = Theme.heroCompactOpacity(progress: stepped, reduceMotion: reduceMotion) > 0
        if compact != isCompact {
            isCompact = compact
        }
    }
}

// MARK: - Backdrop

/// The selected team's light, fixed behind the page from the top of the
/// screen to the hero's foot: the page scrolls over it. Pulling the page
/// down stretches it; under Reduce Motion it keeps its shape and its foot's
/// colour runs on instead. A change of team cross-fades.
struct HomeHeroBackdrop: View {
    let slide: HomeHeroSlide
    /// Where the opponent's light is centred, in the backdrop's frame.
    let glowAnchor: UnitPoint?
    /// From the top of the screen to where the light ends.
    let height: CGFloat
    let scroll: HomeScrollState
    let reduceMotion: Bool
    /// Whether the light moves: the selected team's game is under way, and
    /// nothing asks for stillness (`Theme.ambientMoves`).
    let breathes: Bool

    /// What a change of marks a different light, to fade between.
    private var lightID: String {
        let palette = slide.palette
        return [
            palette.fillHex,
            palette.footHex,
            palette.opponentGlowHex ?? "",
            palette.isDark ? "dark" : "light",
            slide.glowEdge == .leading ? "leading" : "trailing",
        ].joined(separator: "|")
    }

    var body: some View {
        let palette = slide.palette
        let pull = scroll.pull
        VStack(spacing: 0) {
            ZStack {
                HeroBackdrop(palette: palette, glowEdge: slide.glowEdge, glowAnchor: glowAnchor)
                    .id(lightID)
                    .transition(.opacity)
                // A shadow only helps light ink.
                if breathes && !palette.isFlat && palette.inkHex == "FFFFFF" {
                    HomeHeroBreath()
                }
            }
            .frame(height: height + (reduceMotion ? 0 : pull))
            .animation(reduceMotion ? Theme.Motion.reducedFade : .easeInOut(duration: 0.3), value: lightID)

            if reduceMotion && pull > 0 {
                (palette.isDark ? palette.pageTop : palette.foot)
                    .frame(height: pull)
            }

            Spacer(minLength: 0)
        }
        .ignoresSafeArea(edges: [.top, .horizontal])
        .accessibilityHidden(true)
    }
}

/// A live game's light breathing: a band of shadow low on the hero that
/// deepens and lifts, slowly. It only ever darkens, so white ink reads as
/// well or better over it, and it fades out before the hero's foot, where
/// in dark mode the hero meets the page. Decoration: the kicker says
/// "Live".
private struct HomeHeroBreath: View {
    @State private var isDeep = false

    /// One breath in, or out, in seconds.
    private static let period: Double = 4

    private static let stops: [Gradient.Stop] = [
        Gradient.Stop(color: Color.black.opacity(0), location: 0.4),
        Gradient.Stop(color: Color.black.opacity(0.16), location: 0.78),
        Gradient.Stop(color: Color.black.opacity(0), location: 1),
    ]

    var body: some View {
        LinearGradient(stops: Self.stops, startPoint: .top, endPoint: .bottom)
            .opacity(isDeep ? 1 : 0.25)
            .animation(.easeInOut(duration: Self.period).repeatForever(autoreverses: true), value: isDeep)
            .onAppear {
                isDeep = true
            }
            .allowsHitTesting(false)
    }
}

/// The hero's content as it scrolls away: fading as the hero collapses, so
/// nothing of it is left under the bar by the time the page arrives.
struct HomeHeroFade<Content: View>: View {
    let scroll: HomeScrollState
    let content: Content

    init(scroll: HomeScrollState, @ViewBuilder content: () -> Content) {
        self.scroll = scroll
        self.content = content()
    }

    var body: some View {
        content
            .opacity(Double(1 - scroll.progress))
    }
}

// MARK: - Pager

/// The hero's pages, swiped sideways a team at a time, and the rail of
/// chips under them: one per favorite, the selected one lit, each showing
/// its team's page when tapped. With one favorite there is nothing to
/// switch between and no rail.
struct HomeHeroPager: View {
    /// The favorites that share a name and crest, and their codes.
    @Environment(\.teamTags) private var teamTags

    let slides: [HomeHeroSlide]
    /// The team whose page is showing.
    let selected: HomeHeroSlide
    /// The page the reader swiped or tapped to; `nil` until they have,
    /// when the first page shows.
    @Binding var page: TeamRef.ID?
    /// Home's clock (`HomeViewModel.now`), which a UI test may pin.
    let now: Date
    /// The page's height at accessibility text sizes, where the hero keeps
    /// to its share of the screen; `nil` lets each page take its own.
    let pageHeight: CGFloat?
    /// Whether each page carries its own kicker, rather than the bar.
    let showsEyebrow: Bool
    /// Where a game's sheet zooms from.
    let zoomNamespace: Namespace.ID
    let select: @MainActor (TeamRef.ID) -> Void
    let openGame: @MainActor (HomeFeaturedGame) -> Void

    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var margin: CGFloat { Theme.Layout.screenMargin(sizeClass) }

    var body: some View {
        VStack(spacing: Theme.Grid.x3) {
            pages
            if slides.count > 1 {
                chips
            }
        }
        .padding(.top, HomeHero.topPadding)
        .padding(.bottom, Theme.Grid.x3)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("home.hero")
    }

    private var pages: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(alignment: .top, spacing: 0) {
                    ForEach(slides) { slide in
                        HomeHeroPage(
                            slide: slide,
                            now: now,
                            fixedHeight: pageHeight,
                            showsEyebrow: showsEyebrow,
                            zoomNamespace: zoomNamespace,
                            openGame: openGame
                        )
                        .frame(maxWidth: sizeClass == .regular ? HomeHero.regularMaxWidth : CGFloat.infinity)
                        .padding(.horizontal, margin)
                        .containerRelativeFrame(.horizontal)
                        .id(slide.id)
                    }
                }
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.paging)
            .scrollPosition(id: $page, anchor: .leading)
            .scrollIndicators(.hidden)
            .scrollDisabled(slides.count < 2)
            // The pages reorder as games start and end. The reader's team
            // stays on screen; one they no longer follow hands back to the
            // first.
            .onChange(of: slides.map(\.id)) { _, ids in
                guard let current = page else { return }
                if ids.contains(current) {
                    proxy.scrollTo(current, anchor: .leading)
                } else {
                    page = nil
                }
            }
        }
    }

    /// The chips, in the selected team's glass. At accessibility sizes they
    /// stay their size, as a bar's items do, and show large on a long
    /// press.
    private var chips: some View {
        let cap: DynamicTypeSize = dynamicTypeSize.isAccessibilitySize ? .large : .accessibility5
        return HeroChipRail(count: slides.count, margin: margin) {
            ForEach(slides) { slide in
                chip(slide)
            }
        }
        .heroPalette(selected.palette)
        .dynamicTypeSize(...cap)
    }

    private func chip(_ slide: HomeHeroSlide) -> some View {
        let text = HomeFeed.chipText(for: slide.entry, now: now)
        let isSelected = slide.id == selected.id
        let team = slide.entry.team
        let surfaceHex = isSelected ? selected.palette.chipSelectedHex : selected.palette.chipTintHex
        let hint: String = isSelected ? "" : "Shows this team's game."
        return HeroChip(
            title: text.title,
            subtitle: text.subtitle,
            isSelected: isSelected,
            accessibilityLabel: text.spoken,
            identifier: "home.chip.\(slide.id)",
            action: { select(slide.id) }
        ) { size in
            // The chip picks the hero's team; its crest is its label,
            // with its code where two chips would show one crest.
            CutoutCrest(team: team, size: size, onHex: surfaceHex)
                .withoutTeamLinks()
                .teamTagBadge(teamTags[team.id])
        }
        .accessibilityHint(hint)
        .accessibilityShowsLargeContentViewer {
            Text(text.spoken)
        }
    }
}

// MARK: - Page

/// One favorite's page of the hero. With a game: the two crests, away side
/// first, around the countdown, the live score or the final score; the
/// start, channel and venue beneath; and the one button, into the game's
/// sheet. With none: the team's crest over its record, its place, and what
/// its season is waiting for.
///
/// At regular width the crests are larger and the start sits beside the
/// button. At accessibility text sizes the figure goes above the two
/// teams, the start is left to This Week's row, and the text grows only as
/// far as fits the height the hero is given.
struct HomeHeroPage: View {
    let slide: HomeHeroSlide
    let now: Date
    /// The page's height at accessibility text sizes; `nil` elsewhere.
    let fixedHeight: CGFloat?
    let showsEyebrow: Bool
    let zoomNamespace: Namespace.ID
    let openGame: @MainActor (HomeFeaturedGame) -> Void

    @Environment(\.horizontalSizeClass) private var sizeClass
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @ScaledMetric(relativeTo: .title3) private var compactCrest: CGFloat = Theme.Layout.Crest.xl
    @ScaledMetric(relativeTo: .title3) private var regularCrest: CGFloat = Theme.Layout.Crest.xxl
    /// The narrowest a side's column runs beside the figure.
    @ScaledMetric(relativeTo: .headline) private var sideMinWidth: CGFloat = 88

    private var entry: HomeHeroEntry { slide.entry }
    private var palette: Theme.HeroPalette { slide.palette }
    private var isRegular: Bool { sizeClass == .regular }
    private var stacks: Bool { dynamicTypeSize.isAccessibilitySize }

    /// Crests stop growing at accessibility sizes, where the text needs
    /// the room.
    private var crestSize: CGFloat {
        if stacks { return Theme.Layout.Crest.l }
        return isRegular ? regularCrest : compactCrest
    }

    private var figureSize: CGFloat {
        isRegular ? Theme.Typography.regularDisplaySize : Theme.Typography.displaySize
    }

    private var spokenLabel: String {
        HomeFeed.heroSpokenLabel(for: entry, now: now)
    }

    var body: some View {
        Group {
            if let fixedHeight, stacks {
                fitted(height: fixedHeight) {
                    content
                }
            } else {
                content
            }
        }
        .frame(maxWidth: .infinity)
        .heroPalette(palette)
    }

    /// `content` at the largest of a few text sizes that fits `height`:
    /// the hero keeps to its share of the screen, and the text is as large
    /// as that allows.
    private func fitted<Page: View>(height: CGFloat, @ViewBuilder _ page: () -> Page) -> some View {
        let page = page()
        return ViewThatFits(in: .vertical) {
            page.dynamicTypeSize(...DynamicTypeSize.accessibility3)
            page.dynamicTypeSize(...DynamicTypeSize.accessibility1)
            page.dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            page.dynamicTypeSize(...DynamicTypeSize.large)
        }
        .frame(height: height)
    }

    @ViewBuilder
    private var content: some View {
        if let featured = entry.featured {
            if stacks {
                stackedGame(featured)
            } else if isRegular {
                regularGame(featured)
            } else {
                compactGame(featured)
            }
        } else {
            idle
        }
    }

    // MARK: Game

    private func compactGame(_ featured: HomeFeaturedGame) -> some View {
        VStack(spacing: Theme.Grid.x2) {
            VStack(spacing: Theme.Grid.x3) {
                matchup(featured)
                if let meta = HomeFeed.heroMeta(for: featured, now: now) {
                    metaLine(meta)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spokenLabel)

            button(featured)
        }
    }

    private func regularGame(_ featured: HomeFeaturedGame) -> some View {
        VStack(spacing: Theme.Grid.x2) {
            matchup(featured)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(spokenLabel)

            HStack(spacing: Theme.Grid.x2) {
                if let meta = HomeFeed.heroMeta(for: featured, now: now) {
                    // Said with the matchup above.
                    metaLine(meta)
                        .accessibilityHidden(true)
                }
                button(featured)
            }
        }
    }

    private func stackedGame(_ featured: HomeFeaturedGame) -> some View {
        let favoriteIsHome = featured.favoriteIsHome
        return VStack(spacing: Theme.Grid.x1) {
            VStack(spacing: Theme.Grid.x1) {
                if showsEyebrow {
                    eyebrow
                }
                centre(featured)
                HStack(alignment: .top, spacing: Theme.Grid.x2) {
                    side(featured, isFavorite: !favoriteIsHome)
                    side(featured, isFavorite: favoriteIsHome)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(spokenLabel)

            button(featured)
        }
    }

    private var eyebrow: some View {
        HeroEyebrow(HomeFeed.heroEyebrow(for: entry), isLive: entry.kind == .live)
    }

    /// Away on the left, home on the right, as every matchup in the app
    /// reads; between them the countdown or the score.
    private func matchup(_ featured: HomeFeaturedGame) -> some View {
        let favoriteIsHome = featured.favoriteIsHome
        return HStack(alignment: .top, spacing: Theme.Grid.x1) {
            side(featured, isFavorite: !favoriteIsHome)
            centre(featured)
                .layoutPriority(1)
            side(featured, isFavorite: favoriteIsHome)
        }
    }

    /// One side: its crest straight on the hero's colour, traced in the
    /// hero's ink only where it would blend in, over its short name. The
    /// opponent's sits on its own light where the page has one.
    private func side(_ featured: HomeFeaturedGame, isFavorite: Bool) -> some View {
        let name = isFavorite ? entry.team.shortName : opponentName(featured.game)
        return VStack(spacing: Theme.Grid.x1) {
            if isFavorite {
                CutoutCrest(team: entry.team, size: crestSize, onHex: palette.fillHex)
            } else {
                HomeOpponentCrest(
                    game: featured.game,
                    league: entry.team.league,
                    size: crestSize,
                    onHex: palette.opponentGlowHex ?? palette.fillHex
                )
            }
            Text(name)
                .font(Theme.Typography.headline)
                .foregroundStyle(isFavorite ? palette.ink : palette.secondaryInk)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
        }
        .frame(minWidth: stacks ? nil : sideMinWidth, maxWidth: .infinity)
    }

    @ViewBuilder
    private func centre(_ featured: HomeFeaturedGame) -> some View {
        switch featured.phase {
        case .upcoming:
            // Ticks with the device every minute, from Home's moment.
            TimelineView(.periodic(from: .now, by: 60)) { context in
                HomeHeroCountdown(
                    start: featured.game.dateAsDate,
                    now: context.date.addingTimeInterval(HomeHero.clockSkew(now: now)),
                    size: figureSize
                )
            }
        case .live:
            if let live = featured.live {
                HeroScore(away: "\(live.state.awayScore)", home: "\(live.state.homeScore)", size: figureSize)
                    .scoreTransition(value: Double(live.state.awayScore + live.state.homeScore))
            } else {
                HeroFigure("Live", size: figureSize)
            }
        case .final:
            if let score = finalScore(featured) {
                HeroScore(away: score.away, home: score.home, leader: score.winner, size: figureSize)
            } else {
                HeroFigure("Final", size: figureSize)
            }
        }
    }

    private func metaLine(_ meta: String) -> some View {
        Text(meta)
            .font(Theme.Typography.metadata)
            .multilineTextAlignment(.center)
            .lineLimit(2)
            .heroSecondaryInk()
    }

    /// The hero's one button, into the game's sheet.
    private func button(_ featured: HomeFeaturedGame) -> some View {
        HeroCTA(featured.phase == .final ? "Game Recap" : "Game Details", identifier: "home.hero.details") {
            openGame(featured)
        }
        .zoomSource(id: HomeHero.sourceID(for: featured), in: zoomNamespace)
        .accessibilityHint("Opens the game.")
    }

    /// The final score away first, as the matchup reads, and the side that
    /// won; `nil` where the feed published no score.
    private func finalScore(_ featured: HomeFeaturedGame) -> (away: String, home: String, winner: MatchupSide?)? {
        let game = featured.game
        guard !game.score.isEmpty, !game.opponentScore.isEmpty else { return nil }
        let favoriteSide: MatchupSide = featured.favoriteIsHome ? .home : .away
        let opponentSide: MatchupSide = featured.favoriteIsHome ? .away : .home
        let winner: MatchupSide?
        switch GameCardContent.outcome(of: game) {
        case .win: winner = favoriteSide
        case .loss: winner = opponentSide
        case .draw, nil: winner = nil
        }
        return featured.favoriteIsHome
            ? (away: game.opponentScore, home: game.score, winner: winner)
            : (away: game.score, home: game.opponentScore, winner: winner)
    }

    private func opponentName(_ game: Game) -> String {
        game.opponent.isEmpty ? "TBD" : game.opponent
    }

    // MARK: No game

    /// A favorite with no game to lead with: its crest, its record (or its
    /// poll rank before it has one), its name and place, and where its
    /// games will appear. A placeholder of itself while its season loads.
    @ViewBuilder
    private var idle: some View {
        let summary = entry.summary
        let isLoading = summary.status == .loading
        let standing = summary.header.record ?? PollRanks.badge(rank: summary.pollRank)
        let figure: String? = isLoading ? "0-0" : standing
        let headline = [entry.team.shortName, summary.header.standing]
            .compactMap { $0 }
            .joined(separator: " · ")
        let page = VStack(spacing: Theme.Grid.x1) {
            if showsEyebrow {
                eyebrow
            }
            CutoutCrest(team: entry.team, size: crestSize, onHex: palette.fillHex)
            if let figure {
                HeroFigure(figure, size: figureSize)
            }
            Text(headline)
                .font(Theme.Typography.headline)
                .multilineTextAlignment(.center)
            if let sentence = HomeFeed.idleSentence(for: summary) {
                Text(sentence)
                    .font(Theme.Typography.metadata)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .heroSecondaryInk()
                    .frame(maxWidth: 280)
            }
        }
        if isLoading {
            page
                .loadingPlaceholder()
        } else {
            page
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(spokenLabel)
        }
    }
}

/// The time to a game's start as figures over their units — "2 HRS 5 MIN",
/// "1 DAY 4 HRS" — or "Now" once it's reached (`HomeFeed.countdown`).
private struct HomeHeroCountdown: View {
    let start: Date
    let now: Date
    let size: CGFloat

    var body: some View {
        let units = HomeFeed.countdown(to: start, from: now)
        if units.isEmpty {
            HeroFigure("Now", size: size)
        } else {
            HStack(alignment: .firstTextBaseline, spacing: Theme.Grid.x3) {
                ForEach(units, id: \.self) { unit in
                    HeroFigure("\(unit.value)", unit: unit.short, size: size)
                }
            }
        }
    }
}

// MARK: - Bar

/// What Home's bar holds in place of a title. At rest, the selected page's
/// kicker in the hero's ink ("Next up · NFL Week 7"), which fades as the
/// page starts to scroll. Once the hero has collapsed, its one fact as a
/// mini matchup — "KC 2h 5m SEA" between the two crests, the score while
/// it's live or over, the team's name with no game — which opens the game.
///
/// Which of the two it is, and so its ink, follows `HomeScrollState
/// .isCompact` alone, as the bar's background and the gear do: the title
/// sets its own colour scheme from it rather than taking the bar's, which
/// the system hands its items late, and left white ink on the light bar.
///
/// VoiceOver hears "Home", a header, at rest: the hero says its own
/// kicker. Collapsed, it hears the matchup.
struct HomeHeroBarTitle: View {
    @Environment(\.teamTags) private var teamTags

    let slide: HomeHeroSlide
    let scroll: HomeScrollState
    /// The page's colour scheme, which the collapsed bar is drawn in.
    let pageScheme: ColorScheme
    let now: Date
    /// Whether the kicker is drawn here; at accessibility sizes it is in
    /// the page instead.
    let showsEyebrow: Bool
    let reduceMotion: Bool
    let openGame: @MainActor (HomeFeaturedGame) -> Void

    @ScaledMetric(relativeTo: .subheadline) private var crestSize: CGFloat = Theme.Layout.Crest.s

    private var entry: HomeHeroEntry { slide.entry }

    /// The collapsed title's ink: the label colour of the page's scheme,
    /// said outright rather than left to the bar's environment.
    private var compactInk: Color {
        pageScheme == .dark ? Color.white : Color.black
    }

    var body: some View {
        let progress = scroll.progress
        let isCompact = scroll.isCompact
        // Nothing of the compact title shows until the bar has switched
        // with it, so its ink is never on the wrong ground.
        let compact = isCompact ? Theme.heroCompactOpacity(progress: progress, reduceMotion: reduceMotion) : 0
        // The kicker is gone by the time the crests reach the bar.
        let resting = isCompact ? 0 : max(0, 1 - progress * 4)
        ZStack {
            restingTitle
                .opacity(showsEyebrow ? Double(resting) : 0)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Home")
                .accessibilityAddTraits(.isHeader)
                .accessibilityHidden(isCompact)

            compactTitle
                .opacity(Double(compact))
                .allowsHitTesting(isCompact)
                .accessibilityHidden(!isCompact)
        }
        .animation(reduceMotion ? Theme.Motion.reducedFade : nil, value: isCompact)
        // A bar's title stays a bar's size.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .environment(\.colorScheme, isCompact ? pageScheme : slide.palette.barScheme)
    }

    private var restingTitle: some View {
        HeroEyebrow(HomeFeed.heroEyebrow(for: entry), isLive: entry.kind == .live)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .heroPalette(slide.palette)
    }

    @ViewBuilder
    private var compactTitle: some View {
        if let featured = entry.featured {
            Button {
                openGame(featured)
            } label: {
                matchup(featured)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(HomeFeed.heroSpokenLabel(for: entry, now: now))
            .accessibilityHint("Opens the game.")
            .accessibilityIdentifier("home.hero.compact")
        } else {
            HStack(spacing: Theme.Grid.x1) {
                TeamLogo(team: entry.team, size: crestSize)
                Text(TeamTags.name(entry.team.shortName, tag: teamTags[entry.team.id]))
                    .font(Theme.Typography.rowEmphasized)
                    .foregroundStyle(compactInk)
                    .lineLimit(1)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
        }
    }

    /// Away first, as the hero reads.
    private func matchup(_ featured: HomeFeaturedGame) -> some View {
        let favoriteIsHome = featured.favoriteIsHome
        return HStack(spacing: Theme.Grid.x1) {
            crest(featured, isFavorite: !favoriteIsHome)
            Text(abbreviation(featured, isFavorite: !favoriteIsHome))
            fact(featured)
                .fontWeight(.regular)
            Text(abbreviation(featured, isFavorite: favoriteIsHome))
            crest(featured, isFavorite: favoriteIsHome)
        }
        .font(Theme.Typography.rowEmphasized)
        .monospacedDigit()
        .foregroundStyle(compactInk)
        .lineLimit(1)
        .frame(minHeight: Theme.Layout.minimumHitTarget)
        .contentShape(.rect)
    }

    @ViewBuilder
    private func crest(_ featured: HomeFeaturedGame, isFavorite: Bool) -> some View {
        if isFavorite {
            TeamLogo(team: entry.team, size: crestSize)
        } else {
            HomeOpponentLogo(game: featured.game, league: entry.team.league, size: crestSize)
        }
    }

    private func abbreviation(_ featured: HomeFeaturedGame, isFavorite: Bool) -> String {
        if isFavorite {
            let team = entry.team
            return team.abbreviation.isEmpty ? team.shortName : team.abbreviation
        }
        if let known = slide.opponent?.abbreviation, !known.isEmpty {
            return known
        }
        return HomeFeed.opponentAbbreviation(of: featured.game)
    }

    /// The countdown, or the score, away side first.
    @ViewBuilder
    private func fact(_ featured: HomeFeaturedGame) -> some View {
        let game = featured.game
        switch featured.phase {
        case .upcoming:
            TimelineView(.periodic(from: .now, by: 60)) { context in
                Text(HomeFeed.compactCountdown(
                    to: game.dateAsDate,
                    from: context.date.addingTimeInterval(HomeHero.clockSkew(now: now))
                ))
            }
        case .live:
            if let live = featured.live {
                Text(ScoreLine.score(team: "\(live.state.awayScore)", opponent: "\(live.state.homeScore)"))
            } else {
                Text("Live")
            }
        case .final:
            if game.score.isEmpty || game.opponentScore.isEmpty {
                Text("Final")
            } else if featured.favoriteIsHome {
                Text(ScoreLine.score(team: game.opponentScore, opponent: game.score))
            } else {
                Text(ScoreLine.score(team: game.score, opponent: game.opponentScore))
            }
        }
    }
}

// MARK: - Crests

/// An opponent's crest straight on the hero's colour, cut out as the
/// favorite's is (`CutoutCrest`): the schedule's logo, stored and measured
/// under the opponent's id, so it is traced in the hero's ink only where
/// it would blend in; a monogram where the feed gives none. An opponent
/// the feed gave no id has nothing to store its crest under, so its logo
/// is drawn bare.
struct HomeOpponentCrest: View {
    let game: Game
    let league: LeagueID
    let size: CGFloat
    /// The colour behind it, as six hex digits (`Theme.HeroPalette.fillHex`).
    let onHex: String

    var body: some View {
        let standIn = HomeFeed.opponentStandIn(of: game, league: league)
        if game.opponentID.isEmpty, !game.opponentLogo.isEmpty {
            RemoteImage(url: URL(string: game.opponentLogo), showsProgress: false) {
                MonogramTeam(team: standIn, size: size)
            }
            .aspectRatio(contentMode: .fit)
            .frame(width: size, height: size)
            .accessibilityHidden(true)
        } else {
            // Drawn as the league's team, opened as the competition's.
            CutoutCrest(team: standIn, size: size, onHex: onHex)
                .withoutTeamLinks()
                .teamLink(HomeFeed.opponentLinkTeam(of: game, league: league), size: size)
        }
    }
}

/// An opponent's crest on a card or the bar, where nothing is behind it
/// but the surface: the schedule's logo as `TeamLogo` draws any crest, in
/// the variant for the appearance; a monogram where the feed gives none.
struct HomeOpponentLogo: View {
    let game: Game
    let league: LeagueID
    let size: CGFloat

    var body: some View {
        let standIn = HomeFeed.opponentStandIn(of: game, league: league)
        if game.opponentID.isEmpty, !game.opponentLogo.isEmpty {
            RemoteImage(url: URL(string: game.opponentLogo), showsProgress: false) {
                MonogramTeam(team: standIn, size: size)
            }
            .aspectRatio(contentMode: .fit)
            .frame(width: size, height: size)
            .accessibilityHidden(true)
        } else {
            // Drawn as the league's team, opened as the competition's.
            TeamLogo(team: standIn, size: size)
                .withoutTeamLinks()
                .teamLink(HomeFeed.opponentLinkTeam(of: game, league: league), size: size)
        }
    }
}
