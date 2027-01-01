//
//  GameDetailView.swift
//  Hawk Nation
//
//  Created by Stephen Rector on 1/27/20.
//  Copyright © 2020 Stephen Rector. All rights reserved.
//

import SwiftUI

/// The band at the top of a game sheet left to the system grabber and the
/// share and close buttons floating over the header: the buttons' inset, a
/// button's 44 pt and the gap beneath it.
private let sheetButtonClearance: CGFloat = Theme.Layout.cardPadding + Theme.Layout.minimumHitTarget + Theme.Grid.x1

/// The sheet a schedule card opens: the scoreboard over the venue, then the
/// game's sections, refreshed while the game is live.
///
/// The header is the sheet's hero: the venue's photo, or the two teams'
/// light where there is none, with the scoreboard on it, the away side on
/// the left as every matchup in the app reads. Everything beneath follows
/// that order too: the linescore's rows, the comparison rows' columns and
/// the timeline's running scores.
///
/// The box score comes through `LeagueDescriptor.downloadGameSheet`, which
/// reduces each sport's statistics to the same `BoxScore` rows, with a
/// linescore sized from the summary's format and, for hockey and soccer,
/// the sport's own player tables. The game's story (timeline, win
/// probability, injuries) comes from the same summary. Each section is a
/// heading on the page over one card, in an order that follows the game's
/// phase (`GameSheetSection.order(for:)`). Each refresh is one summary
/// request, whose document fills the box score and the venue alike; only a
/// game with its clock running refreshes every ten seconds.
struct GameDetailView: View {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.displayScale) private var displayScale
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme

    /// The header's height at the default text size, the buttons' band
    /// included; it grows with the text on it. At the large detent, at the
    /// medium detent (short enough that the linescore shows beneath it),
    /// and on an iPad's page-sized sheet.
    @ScaledMetric(relativeTo: .body) private var largeHeaderHeight: CGFloat = 280
    @ScaledMetric(relativeTo: .body) private var mediumHeaderHeight: CGFloat = 232
    @ScaledMetric(relativeTo: .body) private var padHeaderHeight: CGFloat = 360

    let game: Game
    let team: TeamRef

    @State private var boxScore: BoxScore?
    @State private var linescore: Linescore?
    @State private var hockey: HockeyBoxScore?
    @State private var soccerLineups: SoccerLineups?
    /// The timeline, win probability and injuries (R-2).
    @State private var story = GameStory.empty
    @State private var gameInfo = GameInfo.empty
    /// The last status a summary gave; `nil` until one has (A-2).
    @State private var refreshedStatus: GameStatus?
    @State private var loading = true
    /// The lineup or box-score player whose sheet is open (C-6).
    @State private var sheetPlayer: GameSheetPlayer?
    /// The scoreboard as an image, for Share (R-3); `nil` until the game
    /// has a score.
    @State private var shareImage: Image?
    /// The detent the sheet rests at. The medium detent keeps the system's
    /// glass and a shorter header; the page's ground and the teams' light
    /// are drawn at the large one.
    @State private var selectedDetent: PresentationDetent
    /// How far the header has scrolled up under the buttons, 0 to 1 in
    /// steps (`collapseStep(offset:headerHeight:barHeight:)`).
    @State private var collapseProgress: CGFloat = 0
    /// The header's height as laid out, which the collapse is measured on.
    @State private var headerHeight: CGFloat = 0
    /// The header text's height, which its dark ground is sized to (G1).
    @State private var headerTextHeight: CGFloat = 0
    /// The buttons' band as laid out, which grows with the text.
    @State private var chromeHeight: CGFloat = 0
    /// The venue photo that has loaded, by its address; `nil` until one
    /// has, or when the summary's failed to.
    @State private var loadedVenueImage: String?

    /// Paces refreshes that produced no sheet: 30 seconds, doubling while
    /// ESPN throttles. See `PollBackoff`.
    @State private var backoff = PollBackoff(base: GameSheet.retryInterval)

    private var settings = AdaptiveSettings()

    init(game: Game, team: TeamRef) {
        self.game = game
        self.team = team
        // An iPad's sheet has the large detent alone (`detents`).
        _selectedDetent = State(initialValue: UIDevice.current.userInterfaceIdiom == .pad ? .large : .medium)
    }

    private var league: LeagueDescriptor { team.league.descriptor }

    /// The followed team as the rest of the app names it ("Sporting", as
    /// in its tab), else the schedule feed's name for it ("Kansas City").
    private var teamLabel: String {
        team.shortName.isEmpty ? game.team : team.shortName
    }

    /// The side of the matchup the followed team is on. Away reads first
    /// throughout the sheet.
    private var followedSide: MatchupSide { game.gameHome ? .home : .away }

    /// A side's name: the followed team's as `teamLabel`, the opponent's
    /// as the schedule feed gives it.
    private func name(_ side: MatchupSide) -> String {
        side == followedSide ? teamLabel : game.opponent
    }

    /// The opponent's side in the summary's header: its abbreviation and
    /// colours. `nil` until a summary lists it.
    private var opponentSide: GameStory.Side? {
        story.side(homeAway: game.gameHome ? "away" : "home")
    }

    /// The followed team's short label (the legend, the compact
    /// scoreboard): the feed's abbreviation where the summary gave one,
    /// else its name.
    private var teamColumnLabel: String {
        let line = linescore.map { game.gameHome ? $0.home : $0.away }
        let abbreviation = game.gameHome ? story.homeAbbreviation : story.awayAbbreviation
        return [line?.abbreviation ?? "", abbreviation].first { !$0.isEmpty } ?? teamLabel
    }

    /// The opponent's short label, as `teamColumnLabel`.
    private var opponentColumnLabel: String {
        let line = linescore.map { game.gameHome ? $0.away : $0.home }
        return [line?.abbreviation ?? "", opponentSide?.abbreviation ?? ""].first { !$0.isEmpty } ?? game.opponent
    }

    /// A side's abbreviation, or its name where the summary gave none.
    private func abbreviation(_ side: MatchupSide) -> String {
        side == followedSide ? teamColumnLabel : opponentColumnLabel
    }

    /// The two teams' accents for marks on a card, in the appearance on
    /// screen: the paired stat bars, their legend and the win-probability
    /// line. The opponent's is moved off the followed team's where the two
    /// would read as one colour (`GameSheetAccents`).
    private var accents: GameSheetAccents {
        GameSheetAccents(
            teamFill: TeamColors.fillHex(for: team),
            teamAlternate: team.alternateColorHex,
            opponentFill: opponentColorHex,
            opponentAlternate: opponentSide?.alternateColor,
            scheme: colorScheme
        )
    }

    /// The followed team's accent (F3).
    private var teamAccent: Color { Color(hexString: accents.team) }

    /// The opponent's accent, from the colours the summary's header gives
    /// it; a neutral grey when it gives none, rather than a made-up colour.
    private var opponentAccent: Color { Color(hexString: accents.opponent) }

    /// A side's accent, for the comparison rows' bars and their legend.
    private func accent(_ side: MatchupSide) -> Color {
        side == followedSide ? teamAccent : opponentAccent
    }

    /// The opponent's colour as the summary gives it, for the header's
    /// light and the page's; `nil` until a summary lists one.
    private var opponentColorHex: String? {
        guard let side = opponentSide, TeamColors.relativeLuminance(hex: side.color) != nil else { return nil }
        return side.color
    }

    /// A side's colour, for the light under the header.
    private func colorHex(_ side: MatchupSide) -> String? {
        side == followedSide ? TeamColors.fillHex(for: team) : opponentColorHex
    }

    /// Whether the game is over, by the refreshed status or the tapped one.
    private var isFinal: Bool {
        GameStatus.shown(refreshed: refreshedStatus, tapped: game).completed
    }

    /// Whether the summary has a box score for a game that has started:
    /// what the linescore, the comparison rows and the player tables wait
    /// for.
    private var hasStats: Bool {
        game.dateAsDate <= Date() && boxScore != nil
    }

    /// The two scores, away then home: the box score's once the game has
    /// started; for a finished game whose summary has none, the schedule
    /// feed's own. `nil` before a score, and for a game that is off.
    private var sheetScores: (away: String, home: String)? {
        if game.cancelled || game.postponed { return nil }
        if game.dateAsDate <= Date(), let boxScore {
            return ("\(boxScore.awayScore)", "\(boxScore.homeScore)")
        }
        if isFinal, !game.score.isEmpty, !game.opponentScore.isEmpty {
            return game.gameHome ? (game.opponentScore, game.score) : (game.score, game.opponentScore)
        }
        return nil
    }

    /// Where the game stands, which words the header and orders the
    /// sections. A game past its start with no score yet reads as one
    /// still to come, as the sheet has always shown it.
    private var phase: GameSheetPhase {
        if game.cancelled { return .cancelled }
        if game.postponed { return .postponed }
        if isFinal { return .final }
        return sheetScores == nil ? .upcoming : .live
    }

    /// Whether the sheet is an iPad's, by the idiom: its form sheet can
    /// report a compact width to its content.
    private var isPad: Bool { UIDevice.current.userInterfaceIdiom == .pad }

    /// Medium and large on iPhone; large alone in regular width, where the
    /// medium detent left a small form sheet showing only the scoreboard,
    /// and at accessibility text sizes, where half a screen cut the
    /// scoreboard itself off partway down.
    private var detents: Set<PresentationDetent> {
        if horizontalSizeClass == .regular || isPad || dynamicTypeSize.isAccessibilitySize {
            return [.large]
        }
        return [.medium, .large]
    }

    /// Whether the sheet is at its large detent, where the page takes the
    /// grouped ground and the teams' light. At the medium detent the
    /// system's glass is the surface, untinted.
    private var showsGround: Bool {
        detents.count == 1 || selectedDetent == .large
    }

    private var margin: CGFloat { Theme.Layout.screenMargin(horizontalSizeClass) }

    /// The band the header keeps clear for the buttons: theirs as laid
    /// out, and never less than at the default text size.
    private var buttonClearance: CGFloat { max(sheetButtonClearance, chromeHeight) }

    private var headerMinHeight: CGFloat {
        if isPad { return padHeaderHeight }
        return showsGround ? largeHeaderHeight : mediumHeaderHeight
    }

    var body: some View {
        ScrollView(.vertical) {
            VStack(spacing: 0) {
                header
                page
            }
        }
        .scrollIndicators(.hidden)
        .scrollEdgeEffectStyle(.soft, for: .top)
        .onScrollGeometryChange(for: CGFloat.self) { geometry in
            Self.collapseStep(
                offset: geometry.contentOffset.y + geometry.contentInsets.top,
                headerHeight: headerHeight,
                barHeight: buttonClearance
            )
        } action: { _, progress in
            collapseProgress = progress
        }
        // No ground of its own at the medium detent: the system sheet
        // draws the surface there (glass), and the header runs under the
        // grabber and the buttons to the sheet's top edge.
        .background {
            if showsGround {
                Theme.Surface.content
                    .ignoresSafeArea()
                    .transition(.opacity)
            }
        }
        .overlay(alignment: .top) {
            chrome
        }
        .motionAnimation(Theme.Motion.stateChange, value: showsGround)
        // Drawn again as the score or status changes.
        .onChange(of: shareLine, initial: true) {
            shareImage = renderShareImage()
        }
        .onChange(of: detents, initial: true) {
            if !detents.contains(selectedDetent) {
                selectedDetent = .large
            }
        }
        .presentationDetents(detents, selection: $selectedDetent)
        // A page-sized sheet on iPad, not the small form sheet.
        .presentationSizing(.page)
        .presentationDragIndicator(.visible)
        // The roster's player sheet, over this one. Its colours and the
        // league its statistics load from are the followed team's: both
        // sides of a game play in that league, and a summary names the
        // opponent by ESPN id only, with no `TeamRef` to draw it in.
        .sheet(item: $sheetPlayer) { player in
            switch player {
            case .soccer(let player):
                PlayerDetailView(player: player, team: team)
                    .teamLinksCloseSheet()
            case .hockey(let player):
                PlayerDetailView(player: player, team: team)
                    .teamLinksCloseSheet()
            }
        }
        .pollingTask {
            let load = await league.downloadGameSheet(
                gameID: game.gameID,
                team: team,
                followedIsHome: game.gameHome,
                competition: game.competition
            )
            guard let sheet = load.sheet else {
                // A cancelled request means the sheet closed: stop quietly.
                if case .failure(.cancelled) = load.response.result { return nil }
                // Keep the last good box score through a failed refresh.
                // With nothing loaded yet, show the "no statistics" message
                // rather than a blank sheet while retrying.
                if loading {
                    boxScore = nil
                    loading = false
                }
                return backoff.delay(after: load.response)
            }

            boxScore = sheet.boxScore
            linescore = sheet.linescore
            hockey = sheet.hockey
            soccerLineups = sheet.soccerLineups
            story = sheet.story
            gameInfo = sheet.info
            // A summary with no status keeps the one already shown.
            if let status = sheet.status {
                refreshedStatus = status
            }
            loading = false
            backoff.reset()
            // A summary that stays fresh longer than the phase's interval is
            // not asked for again before it goes stale, within the backoff's
            // cap, so a long max-age cannot freeze a live sheet.
            return sheet.refreshInterval.map { interval in
                max(interval, min(load.response.maxAge ?? .zero, backoff.cap))
            }
        }
    }

    // MARK: - Collapse

    /// How far the header has collapsed under the buttons
    /// (`Theme.heroCollapseProgress`), in twentieths: the sheet redraws
    /// twenty times as its header scrolls away, not once a frame, and not
    /// at all once it has.
    nonisolated static func collapseStep(offset: CGFloat, headerHeight: CGFloat, barHeight: CGFloat) -> CGFloat {
        let progress = Theme.heroCollapseProgress(offset: offset, heroHeight: headerHeight, barHeight: barHeight)
        return (progress * 20).rounded() / 20
    }

    /// The header text's opacity as the header scrolls away: it dims with
    /// the collapse. Under Reduce Motion it switches, with the compact
    /// scoreboard, at nine tenths. Each line is also gone by the time it
    /// reaches the buttons, wherever it sits (`heroLineOpacity`).
    private var heroTextOpacity: Double {
        if settings.reduceMotion { return collapseProgress >= 0.9 ? 0 : 1 }
        return Double(1 - collapseProgress)
    }

    /// How far over a line of the header fades as it nears the buttons.
    nonisolated static let heroLineFade: CGFloat = Theme.Grid.x2

    /// The opacity of one line of the header as it scrolls up towards the
    /// buttons: full while its top is `heroLineFade` or more below their
    /// foot, which is where the first line rests, and gone by the time it
    /// touches it, so nothing is ever read through a button. `top` and
    /// `foot` are measured from the sheet's top edge.
    nonisolated static func heroLineOpacity(top: CGFloat, foot: CGFloat) -> Double {
        Double(min(max((top - foot) / heroLineFade, 0), 1))
    }

    /// The foot of the share and close buttons, from the sheet's top edge:
    /// their band less the gap under them.
    private var buttonFoot: CGFloat { buttonClearance - Theme.Grid.x1 }

    /// The compact scoreboard's opacity between the buttons
    /// (`Theme.heroCompactOpacity`).
    private var compactOpacity: Double {
        Double(Theme.heroCompactOpacity(progress: collapseProgress, reduceMotion: settings.reduceMotion))
    }

    /// The cross-fade the header's text and the compact scoreboard swap
    /// in under Reduce Motion; otherwise they follow the scroll.
    private var collapseAnimation: Animation? {
        settings.reduceMotion ? Theme.Motion.reducedFade : nil
    }

    // MARK: - Header

    /// "Chiefs @ Raiders" away, "Chiefs vs Chargers" at home or at a neutral
    /// site (G1): the short names, the followed team's first. One name
    /// alone when the other is missing; empty when both are. What VoiceOver
    /// calls the header, and what Share calls a game with no score.
    nonisolated static func formatTitle(team: String, opponent: String, followedIsHome: Bool, neutralSite: Bool) -> String {
        let team = team.trimmingCharacters(in: .whitespacesAndNewlines)
        let opponent = opponent.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !team.isEmpty, !opponent.isEmpty else { return team.isEmpty ? opponent : team }
        let joiner = followedIsHome || neutralSite ? "vs" : "@"
        return "\(team) \(joiner) \(opponent)"
    }

    /// The sheet's title: `formatTitle`, or the event's own name when the
    /// feed named neither side.
    private var title: String {
        let title = Self.formatTitle(
            team: teamLabel,
            opponent: game.opponent,
            followedIsHome: game.gameHome,
            neutralSite: game.neutralSite
        )
        return title.isEmpty ? game.competitionName : title
    }

    /// How far the text's dark ground fades in above the text.
    private static let textScrimFade: CGFloat = Theme.Grid.x6

    /// The dark ground's strength where the text begins, held or deepened
    /// beneath it. White text over a white stadium photo under black at
    /// this strength reads at 4.7:1, so the header reads on any photo (G1).
    nonisolated static let textScrimOpacity = 0.55

    /// The ground's strength at the header's foot, under the detail line.
    nonisolated static let textScrimFootOpacity = 0.8

    /// The text's dark ground (G1), `textHeight` tall plus `fade` above it:
    /// clear at its top, `textScrimOpacity` where the text starts, and
    /// `textScrimFootOpacity` at the foot. Drawn through
    /// `adaptiveGradientScrim`, so Increase Contrast deepens it and Reduce
    /// Transparency makes it opaque (X-5).
    nonisolated static func textScrimStops(textHeight: CGFloat, fade: CGFloat) -> [Theme.ScrimStop] {
        let total = max(textHeight, 0) + max(fade, 0)
        let textTop = total > 0 ? min(max(fade / total, 0), 1) : 0
        return [
            Theme.ScrimStop(opacity: 0, location: 0),
            Theme.ScrimStop(opacity: textScrimOpacity, location: textTop),
            Theme.ScrimStop(opacity: textScrimFootOpacity, location: 1),
        ]
    }

    /// A light shade under the grabber and the floating buttons, which
    /// are clear glass over the photo: held to the buttons' foot, so their
    /// symbols read on any photo, then gone.
    private static let topScrimStops = [
        Theme.ScrimStop(opacity: 0.3, location: 0),
        Theme.ScrimStop(opacity: 0.3, location: 0.7),
        Theme.ScrimStop(opacity: 0, location: 1),
    ]

    /// White ink, as text over a photo's dark ground takes.
    private static let photoPalette = Theme.HeroPalette(fillHex: "000000", scheme: .dark)

    /// Black ink on white, for the scoreboard Share draws on a plain card.
    private static let sharePalette = Theme.HeroPalette(fillHex: "FFFFFF", scheme: .light)

    /// The widest the scoreboard runs, so an iPad's sheet doesn't set the
    /// two crests a page apart.
    private static let scoreboardWidth: CGFloat = 440

    /// The header's colours with no photo behind it: the followed team's,
    /// with the opponent's glowing behind its crest once a summary names
    /// it. The light scheme's in both appearances: the header is a band
    /// with an edge here, not a hero that fades into a dark page.
    private var teamPalette: Theme.HeroPalette {
        Theme.HeroPalette(
            fillHex: TeamColors.fillHex(for: team),
            opponentHex: opponentColorHex,
            scheme: .light,
            intensity: settings.ambientIntensity
        )
    }

    /// Whether the league or the summary has a venue image to show.
    private var showsVenue: Bool {
        league.venueBackdropAsset != nil || !gameInfo.venueImage.isEmpty
    }

    /// Whether a venue image is on screen: the league's bundled one, or
    /// the summary's once it has loaded. Until then, and where there is
    /// none, the header is the teams' light.
    private var hasPhoto: Bool {
        if league.venueBackdropAsset != nil { return true }
        return !gameInfo.venueImage.isEmpty && loadedVenueImage == gameInfo.venueImage
    }

    /// The colours the header's text and crests are drawn in.
    private var headerPalette: Theme.HeroPalette {
        hasPhoto ? Self.photoPalette : teamPalette
    }

    /// Where the opponent's glow is centred: behind its crest, which sits
    /// at the header's edge a little under the text's top.
    private var glowAnchor: UnitPoint {
        let x: CGFloat = game.gameHome ? -0.08 : 1.04
        guard headerHeight > 0 else { return UnitPoint(x: x, y: 0.5) }
        let crestCentre = headerHeight - headerTextHeight + Theme.Grid.x8
        return UnitPoint(x: x, y: min(max(crestCentre / headerHeight, 0), 1))
    }

    /// The sheet's hero: the scoreboard over the venue, or over the two
    /// teams' light.
    ///
    /// At least `headerMinHeight` tall, and taller when the text needs it:
    /// the backdrop sits behind the text rather than fixing its height. It
    /// runs to the sheet's top edge, under the grabber and the buttons; the
    /// text sits at its foot.
    private var header: some View {
        VStack(spacing: 0) {
            // Below the grabber and the buttons; the backdrop runs on
            // under them.
            Spacer(minLength: buttonClearance)

            heroText
        }
        .frame(maxWidth: .infinity, minHeight: headerMinHeight, alignment: .bottom)
        .background {
            headerBackdrop
        }
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.height
        } action: { height in
            headerHeight = height
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("gameDetail.hero")
    }

    /// The scoreboard and its lines in the header's ink. No radius of its
    /// own: the header runs to the sheet's top edge, whose corners round it
    /// concentric with the device.
    private var heroText: some View {
        heroScoreboard
            .heroPalette(headerPalette)
            .frame(maxWidth: Self.scoreboardWidth)
            .frame(maxWidth: .infinity)
            .padding(.horizontal, margin)
            .padding(.top, Theme.Grid.x1)
            .padding(.bottom, Theme.Grid.x3)
            // A photo's dark ground is sized to the text.
            .onGeometryChange(for: CGFloat.self) { proxy in
                proxy.size.height
            } action: { height in
                headerTextHeight = height
            }
            .opacity(heroTextOpacity)
            .animation(collapseAnimation, value: heroTextOpacity)
    }

    /// The scoreboard, or while the first summary loads the same layout
    /// over a placeholder score, redacted (D-7): the placeholder can't
    /// drift from the layout it stands in for.
    @ViewBuilder
    private var heroScoreboard: some View {
        if loading {
            scoreboard(placeholderHeadline)
                .loadingPlaceholder()
        } else {
            scoreboard(headline(compact: !showsGround))
        }
    }

    private func scoreboard(_ headline: GameSheetHeadline) -> some View {
        GameSheetScoreboard(headline: headline, isCompact: !showsGround, fadeFoot: buttonFoot) { side, size in
            crest(side, size: size, onHex: headerPalette.fillHex)
        }
    }

    /// The venue's photo with its scrims, over the two teams' light, which
    /// shows until a photo has loaded and where there is none.
    private var headerBackdrop: some View {
        ZStack(alignment: .bottom) {
            HeroBackdrop(
                palette: teamPalette,
                glowEdge: game.gameHome ? .leading : .trailing,
                glowAnchor: glowAnchor
            )

            if showsVenue {
                venueLayer
                    .opacity(hasPhoto ? 1 : 0)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .clipped()
        .animation(Theme.Motion.reducedFade, value: hasPhoto)
        // Mirrors what's left into any safe area beside the header
        // (landscape), where `ignoresSafeArea` used to stretch it.
        .backgroundExtensionEffect()
    }

    private var venueLayer: some View {
        ZStack(alignment: .bottom) {
            // The photo fills the header and is cropped to it, never
            // stretched.
            Color.clear
                .overlay {
                    venueImage
                }
                .clipped()

            Color.black
                .adaptiveGradientScrim(Self.topScrimStops)
                .frame(height: buttonClearance + Theme.Grid.x2)
                .frame(maxHeight: .infinity, alignment: .top)

            Color.black
                .adaptiveGradientScrim(Self.textScrimStops(textHeight: headerTextHeight, fade: Self.textScrimFade))
                .frame(height: headerTextHeight + Self.textScrimFade)
        }
    }

    /// The league's bundled backdrop, or the summary's venue photo.
    @ViewBuilder
    private var venueImage: some View {
        if let backdrop = league.venueBackdropAsset {
            Image(backdrop)
                .resizable()
                .aspectRatio(contentMode: .fill)
        } else {
            let address: String = gameInfo.venueImage
            RemoteImage(
                url: URL(string: address),
                showsProgress: false,
                onLoad: { loaded in
                    loadedVenueImage = loaded ? address : nil
                }
            ) {
                Color.clear
            }
            .aspectRatio(contentMode: .fill)
            .id(address)
        }
    }

    /// A side's crest. On the header, the variant for the colour behind
    /// it (`onHex`), cut out as a team page's is; on a neutral surface,
    /// the plain crest. The opponent's is the schedule feed's one image.
    @ViewBuilder
    private func crest(_ side: MatchupSide, size: CGFloat, onHex: String?) -> some View {
        if side == followedSide {
            if let onHex {
                CutoutCrest(team: team, size: size, onHex: onHex)
            } else {
                TeamLogo(team: team, size: size)
            }
        } else {
            // Fitted to its square, as `TeamLogo` fits its own: a filled
            // wide crest spilled over the scoreline (B-10).
            RemoteImage(url: URL(string: game.opponentLogo)) {
                Image("blankTeam")
                    .resizable()
            }
            .aspectRatio(contentMode: .fit)
            .frame(width: size, height: size)
            .accessibilityHidden(true)
            .teamLink(HomeFeed.opponentLinkTeam(of: game, league: team.league), size: size)
        }
    }

    // MARK: - Headline

    /// The score the loading placeholder lays out, redacted: two digits,
    /// about the width of most.
    private static let placeholderScore = "00"

    /// Which of the two figures stand out (G2): once the game is over, the
    /// winner's alone; both while it's on, before a score, or level.
    /// `team` is the first figure, `opponent` the second.
    nonisolated static func scoreEmphasis(team: String, opponent: String, completed: Bool) -> GameScoreEmphasis {
        guard completed, let teamScore = Int(team), let opponentScore = Int(opponent), teamScore != opponentScore else {
            return GameScoreEmphasis(team: true, opponent: true)
        }
        return GameScoreEmphasis(team: teamScore > opponentScore, opponent: opponentScore > teamScore)
    }

    /// The side that won a finished game, which the scoreboard picks out
    /// (`scoreEmphasis`); `nil` while it's on, before a score, or level.
    nonisolated static func winner(away: String, home: String, completed: Bool) -> MatchupSide? {
        let emphasis = scoreEmphasis(team: away, opponent: home, completed: completed)
        guard emphasis.team != emphasis.opponent else { return nil }
        return emphasis.team ? .away : .home
    }

    /// A start time as the scoreboard's figure: its digits ("8:25",
    /// "20:25"), and the rest ("PM") as the unit beneath where the locale
    /// writes one. A time with no digits comes back whole.
    nonisolated static func kickoffFigure(_ time: String) -> (value: String, unit: String?) {
        var parts: [String] = time.split(whereSeparator: \.isWhitespace).map { String($0) }
        guard let index = parts.firstIndex(where: { $0.contains(where: \.isNumber) }) else {
            return (time, nil)
        }
        let value = parts.remove(at: index)
        let unit = parts.joined(separator: " ")
        return (value, unit.isEmpty ? nil : unit)
    }

    /// "Final", or the feed's own word for how it ended where it says more
    /// ("Final/OT", "Final/SO").
    nonisolated static func finalLabel(detail: String) -> String {
        let detail = detail.trimmingCharacters(in: .whitespacesAndNewlines)
        return detail.hasPrefix("Final") ? detail : "Final"
    }

    /// The kicker over the scoreboard: what the game is part of and where
    /// it stands ("Week 6 · Final"); a game under way says "Live" and how
    /// far in ("Live · 2nd Quarter · 14:14"); one still to come names what
    /// it is part of alone.
    nonisolated static func eyebrow(phase: GameSheetPhase, competition: String, liveStage: String?, finalLabel: String) -> String {
        let parts: [String]
        switch phase {
        case .upcoming:
            parts = [competition]
        case .live:
            parts = ["Live", liveStage ?? ""]
        case .final:
            parts = [competition, finalLabel]
        case .cancelled:
            parts = [competition, "Canceled"]
        case .postponed:
            parts = [competition, "Postponed"]
        }
        return parts.filter { !$0.isEmpty }.joined(separator: " · ")
    }

    /// The line under a finished game's scoreboard: who won, or the
    /// league's word for a level game; `nil` without both scores.
    nonisolated static func resultLine(awayName: String, homeName: String, away: String, home: String, drawLabel: String) -> String? {
        guard let awayScore = Int(away), let homeScore = Int(home) else { return nil }
        if awayScore == homeScore { return drawLabel }
        let winner = awayScore > homeScore ? awayName : homeName
        return winner.isEmpty ? nil : "\(winner) won"
    }

    /// What the game is part of: a cup, a week or a season stage, else its
    /// league.
    private var competitionLabel: String {
        GameCardContent.competitionLabel(of: game, league: team.league) ?? league.displayName
    }

    /// The period and clock of the game in progress, by the refreshed
    /// status: "2nd Quarter · 14:14", "Halftime", "5th Inning". `nil` where
    /// the feed gives no period.
    private var liveStage: String? {
        let shown = GameStatus.shown(refreshed: refreshedStatus, tapped: game)
        var current = game
        current.gameHalftime = shown.halftime
        current.gamePeriod = shown.period
        current.gameClock = shown.clock
        return GameCardContent.liveStage(of: current, league: league)
    }

    private var finalLabel: String {
        Self.finalLabel(detail: GameStatus.shown(refreshed: refreshedStatus, tapped: game).detail)
    }

    /// What sits between the crests: the score, the start time of a game
    /// still to come, or nothing for a game that is off.
    private var figure: GameSheetFigure {
        if let scores = sheetScores {
            let winner = Self.winner(away: scores.away, home: scores.home, completed: isFinal)
            return .score(away: scores.away, home: scores.home, leader: winner)
        }
        guard phase == .upcoming else { return .blank }
        guard !game.date.isEmpty else { return .kickoff(value: "TBD", unit: nil) }
        let time = Self.kickoffFigure(GameCardContent.timeLabel(of: game.dateAsDate))
        return .kickoff(value: time.value, unit: time.unit)
    }

    /// The line under the scoreboard: a finished game's result; the day of
    /// one still to come, whose time is the figure above.
    private var resultLine: String? {
        switch phase {
        case .final:
            guard let scores = sheetScores else { return nil }
            return Self.resultLine(
                awayName: name(.away),
                homeName: name(.home),
                away: scores.away,
                home: scores.home,
                drawLabel: league.drawLabel
            )
        case .upcoming:
            return game.date.isEmpty ? nil : GameCardContent.fullDate(of: game.dateAsDate, now: .now)
        case .live, .cancelled, .postponed:
            return nil
        }
    }

    /// The venue, then its city and state for a game still to come, where
    /// the league's summaries give them cleanly (see
    /// `LeagueDescriptor.venueBackdropAsset`). A finished game adds its
    /// attendance where the summary gives one.
    private var venueLine: String {
        let line = Self.formatVenueLine(
            location: game.location,
            city: gameInfo.city,
            state: gameInfo.state,
            showsAddress: league.venueBackdropAsset == nil && phase == .upcoming
        )
        guard isFinal, let attendance = Self.formatAttendance(gameInfo.attendance) else { return line }
        return line.isEmpty ? attendance : "\(line) · \(attendance)"
    }

    /// "Att. 73,421" from the summary's attendance; `nil` when it is
    /// missing, zero or not a number.
    nonisolated static func formatAttendance(_ attendance: String, locale: Locale = .current) -> String? {
        guard let count = Int(attendance.trimmingCharacters(in: .whitespacesAndNewlines)), count > 0 else { return nil }
        return "Att. \(count.formatted(.number.locale(locale)))"
    }

    /// "Venue · City, State" from the parts that aren't empty (A-19), so a
    /// summary that failed or gave no address leaves no "Venue · , ".
    /// Empty when there are none. `showsAddress` false gives the venue only.
    nonisolated static func formatVenueLine(location: String, city: String, state: String, showsAddress: Bool) -> String {
        func nonEmpty(_ parts: [String]) -> [String] {
            parts
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty }
        }
        let address = showsAddress ? nonEmpty([city, state]).joined(separator: ", ") : ""
        return nonEmpty([location, address]).joined(separator: " · ")
    }

    /// The header's one line of detail, "Sun, Oct 4 · 8:25 PM · CBS ·
    /// Arrowhead Stadium · Att. 73,640": the sheet's one date style (the
    /// schedule's `GameCardContent.fullDate`), the start, the channel and
    /// the venue. A game still to come leaves out the day and time, which
    /// stand above it. No date for a game the feed gave none; no channel
    /// for the parser's "TBD" (A-19).
    private var detailLine: String {
        var parts: [String] = []
        if phase != .upcoming, !game.date.isEmpty {
            parts.append(GameCardContent.fullStart(of: game.dateAsDate, now: .now))
        }
        if let broadcast = GameCardContent.broadcast(of: game) {
            parts.append(broadcast)
        }
        if !venueLine.isEmpty {
            parts.append(venueLine)
        }
        return parts.joined(separator: " · ")
    }

    /// What VoiceOver reads for the scoreboard, the header's heading:
    /// "Chiefs vs Chargers. Chargers 6, Chiefs 22".
    private var scoreboardLabel: String {
        switch figure {
        case .score(let away, let home, _):
            return "\(title). \(name(.away)) \(away), \(name(.home)) \(home)"
        case .kickoff(let value, let unit):
            return "\(title), \([value, unit ?? ""].filter { !$0.isEmpty }.joined(separator: " "))"
        case .blank:
            return title
        }
    }

    /// Everything the header says. `compact` is the medium detent's
    /// shorter header, which leaves a finished game's result line to the
    /// two figures.
    private func headline(compact: Bool) -> GameSheetHeadline {
        let currentPhase = phase
        return GameSheetHeadline(
            eyebrow: Self.eyebrow(
                phase: currentPhase,
                competition: competitionLabel,
                liveStage: liveStage,
                finalLabel: finalLabel
            ),
            isLive: currentPhase == .live,
            figure: figure,
            awayName: name(.away),
            homeName: name(.home),
            result: compact && currentPhase == .final ? nil : resultLine,
            detail: detailLine,
            spokenLabel: scoreboardLabel
        )
    }

    /// The header while the first summary loads: the tapped game's, over a
    /// placeholder score.
    private var placeholderHeadline: GameSheetHeadline {
        var placeholder = headline(compact: !showsGround)
        placeholder.figure = .score(away: Self.placeholderScore, home: Self.placeholderScore, leader: nil)
        return placeholder
    }

    // MARK: - Chrome

    /// The glass the share and close buttons are made of: clear over the
    /// photo, tinted over the team's colour, and plain once the header has
    /// scrolled away and the page passes beneath them.
    private var chromeStyle: ChromeStyle {
        if collapseProgress >= 1 { return .bar }
        return hasPhoto ? .overMedia : .onTeam(fillHex: teamPalette.fillHex)
    }

    /// Share and close, floating over the header, and between them the
    /// compact scoreboard once the header has scrolled away. No band
    /// behind them: the page fades out softly as it passes under.
    private var chrome: some View {
        GlassEffectContainer(spacing: Theme.Layout.groupGap) {
            HStack(alignment: .center, spacing: Theme.Layout.groupGap) {
                shareButton
                compactScoreboard
                    .frame(maxWidth: .infinity)
                ChromeButton(
                    systemImage: "xmark",
                    label: "Close",
                    style: chromeStyle,
                    identifier: "gameDetail.close"
                ) {
                    dismiss()
                }
            }
        }
        // The symbols stop growing with the text at the largest standard
        // size, as the crest picker's "+" does.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .padding(.horizontal, margin)
        .padding(.top, Theme.Layout.cardPadding)
        .padding(.bottom, Theme.Grid.x1)
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.size.height
        } action: { height in
            chromeHeight = height
        }
        .background(alignment: .top) {
            softEdge
        }
        .animation(collapseAnimation, value: compactOpacity)
    }

    /// The page's ground fading out under the buttons once the header has
    /// scrolled away, so rows dissolve as they pass beneath rather than
    /// meeting a hard edge.
    private var softEdge: some View {
        Theme.Surface.content
            .mask {
                LinearGradient(
                    stops: [
                        Gradient.Stop(color: .black, location: 0),
                        Gradient.Stop(color: .black, location: 0.5),
                        Gradient.Stop(color: .clear, location: 1),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
            }
            .frame(height: buttonClearance + Theme.Grid.x3)
            .ignoresSafeArea(edges: .top)
            .opacity(showsGround ? compactOpacity : 0)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    /// The scoreboard in one line between the buttons, fading in over the
    /// last quarter of the header's collapse.
    @ViewBuilder
    private var compactScoreboard: some View {
        let opacity = compactOpacity
        if opacity > 0, !loading {
            CompactScoreboard(line: compactLine, status: compactStatus, spokenLabel: compactLabel) { side, size in
                crest(side, size: size, onHex: nil)
            }
            .opacity(opacity)
            // A readout, not a control: the page scrolls from under it.
            .allowsHitTesting(false)
            .accessibilityHidden(opacity < 1)
        } else {
            Spacer(minLength: 0)
        }
    }

    /// "LAC 6–22 KC", away first; before a score, "LAC at KC".
    private var compactLine: String {
        if let scores = sheetScores {
            return "\(abbreviation(.away)) \(scores.away)\(ScoreLine.separator)\(scores.home) \(abbreviation(.home))"
        }
        return "\(abbreviation(.away)) \(game.neutralSite ? "vs" : "at") \(abbreviation(.home))"
    }

    /// The compact scoreboard's second line: where the game stands.
    private var compactStatus: String {
        switch phase {
        case .final:
            return finalLabel
        case .live:
            return ["Live", liveStage ?? ""].filter { !$0.isEmpty }.joined(separator: " · ")
        case .upcoming:
            return game.date.isEmpty ? "TBD" : GameCardContent.timeLabel(of: game.dateAsDate)
        case .cancelled:
            return "Canceled"
        case .postponed:
            return "Postponed"
        }
    }

    private var compactLabel: String {
        var parts: [String] = []
        if let scores = sheetScores {
            parts.append("\(name(.away)) \(scores.away), \(name(.home)) \(scores.home)")
        } else {
            parts.append(title)
        }
        parts.append(compactStatus)
        return parts.filter { !$0.isEmpty }.joined(separator: ", ")
    }

    // MARK: - Page

    /// The sections under the header, each a heading on the page over one
    /// card, on the two teams' light at the large detent.
    private var page: some View {
        VStack(alignment: .leading, spacing: Theme.Layout.sectionGap) {
            if loading {
                loadingSection
            } else {
                sections
            }
        }
        .padding(.horizontal, margin)
        .padding(.top, Theme.Grid.x2)
        .padding(.bottom, Theme.Layout.sectionGap)
        .readableContentWidth()
        .background(alignment: .top) {
            if showsGround {
                TwoTeamGlow(
                    awayHex: colorHex(.away),
                    homeHex: colorHex(.home),
                    winner: winner
                )
                .transition(.opacity)
            }
        }
    }

    /// The side that won, once the game is over; its light is the stronger.
    private var winner: MatchupSide? {
        guard let scores = sheetScores else { return nil }
        return Self.winner(away: scores.away, home: scores.home, completed: isFinal)
    }

    /// A linescore's layout over placeholder figures, redacted, while the
    /// first summary loads.
    private var loadingSection: some View {
        GameSheetSectionView("Linescore", identifier: "gameDetail.section.loading") {
            LinescoreView(linescore: Self.placeholderLinescore)
                .padding(.horizontal, Theme.Layout.cardPadding)
                .padding(.vertical, Theme.Grid.x1)
        }
        .loadingPlaceholder()
    }

    private static let placeholderLinescore = Linescore(
        periodLabels: ["1", "2", "3", "4"],
        home: Linescore.Line(
            homeAway: "home",
            abbreviation: "HOME",
            periods: [String](repeating: placeholderScore, count: 4),
            total: placeholderScore
        ),
        away: Linescore.Line(
            homeAway: "away",
            abbreviation: "AWAY",
            periods: [String](repeating: placeholderScore, count: 4),
            total: placeholderScore
        )
    )

    /// The sections with something to show, in the phase's order.
    private var visibleSections: [GameSheetSection] {
        GameSheetSection.order(for: phase).filter { hasContent($0) }
    }

    private func hasContent(_ section: GameSheetSection) -> Bool {
        switch section {
        case .linescore:
            return hasStats && linescore != nil
        case .teamStats:
            return hasStats && !(boxScore?.rows.isEmpty ?? true)
        case .timeline:
            return !story.timeline.isEmpty
        case .winProbability:
            return story.winProbability.count > 1
        case .boxScore:
            return hasStats && (hockeyTables != nil || lineups != nil)
        case .injuries:
            return story.injuries.contains { !$0.injuries.isEmpty }
        }
    }

    @ViewBuilder
    private var sections: some View {
        if game.cancelled {
            emptyState(
                "Game canceled",
                systemImage: "calendar.badge.minus",
                detail: "This game has been canceled."
            )
        } else if game.postponed {
            emptyState(
                "Game postponed",
                systemImage: "calendar.badge.clock",
                detail: "This game has been postponed."
            )
        } else {
            ForEach(visibleSections) { section in
                sectionView(section)
            }
            if !hasStats {
                // A pre-game summary still carries injuries, above.
                emptyState(
                    "No game statistics yet",
                    systemImage: "chart.bar",
                    detail: "Please check back later."
                )
            }
        }
    }

    @ViewBuilder
    private func sectionView(_ section: GameSheetSection) -> some View {
        switch section {
        case .linescore:
            linescoreSection
        case .teamStats:
            teamStatsSection
        case .timeline:
            // A row's player opens the sheet the lineup or box-score row
            // for the same athlete id would (C-6).
            GameTimelineSection(
                story: story,
                league: league,
                player: { [soccerLineups, hockey] athleteID in
                    GameSheetPlayer(athleteID: athleteID, soccerLineups: soccerLineups, hockey: hockey)
                },
                onPlayer: { sheetPlayer = $0 }
            )
        case .winProbability:
            WinProbabilitySection(
                story: story,
                league: league,
                followedIsHome: game.gameHome,
                accent: teamAccent
            )
        case .boxScore:
            boxScoreSection
        case .injuries:
            GameInjuriesSection(reports: story.injuries.filter { !$0.injuries.isEmpty })
        }
    }

    @ViewBuilder
    private var linescoreSection: some View {
        if let linescore {
            GameSheetSectionView("Linescore", identifier: "gameDetail.section.linescore") {
                LinescoreView(linescore: linescore)
                    .padding(.horizontal, Theme.Layout.cardPadding)
                    .padding(.vertical, Theme.Grid.x1)
            }
        }
    }

    /// The hockey box score once it lists a player: a summary from before
    /// the puck drops names the sides with no one under them.
    private var hockeyTables: HockeyBoxScore? {
        guard let hockey else { return nil }
        let listsPlayers = hockey.teams.contains { team in
            !team.forwards.isEmpty || !team.defense.isEmpty || !team.goalies.isEmpty
        }
        return listsPlayers ? hockey : nil
    }

    /// The soccer lineups once either side has one.
    private var lineups: SoccerLineups? {
        guard let soccerLineups else { return nil }
        let listsPlayers = soccerLineups.lineups.contains { lineup in
            !lineup.starters.isEmpty || !lineup.substitutes.isEmpty
        }
        return listsPlayers ? soccerLineups : nil
    }

    /// The sport's own tables, after the comparison rows every sport
    /// shares.
    @ViewBuilder
    private var boxScoreSection: some View {
        if let hockeyTables {
            HockeyBoxScoreView(boxScore: hockeyTables, onPlayer: { sheetPlayer = $0 })
        }
        if let lineups {
            SoccerLineupsView(lineups: lineups, onPlayer: { sheetPlayer = $0 })
        }
    }

    /// The sheet's one empty state: a card with a symbol, what is missing
    /// and why.
    private func emptyState(_ title: String, systemImage: String, detail: String) -> some View {
        ContentUnavailableView {
            Label {
                Text(title)
                    .font(Theme.Typography.headline)
            } icon: {
                Image(systemName: systemImage)
                    .font(.title2)
                    .foregroundStyle(.secondary)
            }
        } description: {
            Text(detail)
                .font(Theme.Typography.metadata)
                .foregroundStyle(Theme.Palette.metadata)
        }
        .frame(maxWidth: .infinity)
        .contentCard()
    }

    // MARK: - Team stats

    /// The comparison rows, the away side's figure on the left as the
    /// scoreboard reads, each over a pair of bars in the two teams' accents
    /// sized to the two figures (G5). A row whose figures aren't numbers
    /// has no bars. The legend in the heading says which colour is whose.
    @ViewBuilder
    private var teamStatsSection: some View {
        if let boxScore, !boxScore.rows.isEmpty {
            GameSheetSectionView("Team Stats", identifier: "gameDetail.section.teamStats") {
                StatLegend(
                    away: abbreviation(.away),
                    home: abbreviation(.home),
                    awayColor: accent(.away),
                    homeColor: accent(.home)
                )
            } content: {
                VStack(spacing: 0) {
                    ForEach(boxScore.rows) { row in
                        statRow(row)
                    }
                }
                .padding(.horizontal, Theme.Layout.cardPadding)
                .padding(.vertical, Theme.Grid.x1)
            }
        }
    }

    private func statRow(_ row: BoxScore.Row) -> some View {
        VStack(spacing: Theme.Grid.half) {
            StatRowView(
                title: row.title,
                homeStat: row.home,
                awayStat: row.away,
                homeName: name(.home),
                awayName: name(.away)
            )
            if let split = StatBarSplit(team: row.away, opponent: row.home) {
                StatBarPair(split: split, leadingColor: accent(.away), trailingColor: accent(.home))
            }
        }
        .frame(minHeight: Theme.Layout.Row.double)
    }

    // MARK: - Share

    /// "Chargers 6–22 Chiefs · Final": the scoreline as the scoreboard
    /// reads it, away first, and its status; before a score, the matchup
    /// and date.
    private var shareLine: String {
        guard let scores = sheetScores else {
            let date = game.date.isEmpty ? "" : GameCardContent.fullDate(of: game.dateAsDate, now: .now)
            return date.isEmpty ? title : "\(title) · \(date)"
        }
        let status: String = isFinal ? finalLabel : (liveStage ?? "")
        let line = "\(name(.away)) \(scores.away)\(ScoreLine.separator)\(scores.home) \(name(.home))"
        return line + (status.isEmpty ? "" : " · \(status)")
    }

    /// Shares the scoreboard image, the score line and the game's ESPN page:
    /// not a `myteams://` link, which means nothing without the app.
    @ViewBuilder
    private var shareButton: some View {
        let webURL: URL? = (game.competition ?? team.league).gameWebURL(gameID: game.gameID)
        if loading || (shareImage == nil && webURL == nil) {
            // Holds the button's place, so the compact scoreboard stays
            // centred.
            ChromeGlyph(systemImage: "square.and.arrow.up")
                .hidden()
                .accessibilityHidden(true)
        } else {
            let message = Text([shareLine, webURL?.absoluteString].compactMap { $0 }.joined(separator: "\n"))
            Group {
                if let shareImage {
                    ShareLink(item: shareImage, message: message, preview: SharePreview(shareLine, image: shareImage)) {
                        ChromeGlyph(systemImage: "square.and.arrow.up")
                    }
                } else if let webURL {
                    ShareLink(item: webURL, message: message, preview: SharePreview(shareLine)) {
                        ChromeGlyph(systemImage: "square.and.arrow.up")
                    }
                }
            }
            .buttonStyle(.plain)
            .chromeGlass(chromeStyle, in: Circle())
            .accessibilityLabel("Share")
            .accessibilityIdentifier("gameDetail.share")
        }
    }

    /// The scoreboard on a plain card, light, at the screen's scale.
    private func renderShareImage() -> Image? {
        guard sheetScores != nil else { return nil }
        let card = GameSheetScoreboard(headline: headline(compact: false), isCompact: false, fadeFoot: nil) { side, size in
            crest(side, size: size, onHex: Self.sharePalette.fillHex)
        }
        .heroPalette(Self.sharePalette)
        .padding(Theme.Grid.x3)
        .frame(width: 360)
        .background(Color.white)
        .environment(\.colorScheme, .light)
        let renderer = ImageRenderer(content: card)
        renderer.scale = displayScale
        return renderer.cgImage.map { Image(decorative: $0, scale: displayScale) }
    }
}

// MARK: - Phase and sections

/// Where a game stands, as its sheet words the header and orders its
/// sections.
enum GameSheetPhase: Hashable, Sendable {
    case upcoming
    case live
    case final
    case cancelled
    case postponed
}

/// One of a game sheet's sections: a heading on the page over one card.
enum GameSheetSection: String, Hashable, Sendable, CaseIterable, Identifiable {
    case linescore
    case teamStats
    case timeline
    case winProbability
    /// The sport's own player tables: hockey's skaters and goalies,
    /// soccer's lineups.
    case boxScore
    case injuries

    var id: String { rawValue }

    /// The order a game's sections come in. A finished game leads with its
    /// figures, then how it went; one under way leads with how it is
    /// going; one still to come has who is missing first. The sheet leaves
    /// out a section with nothing to show.
    static func order(for phase: GameSheetPhase) -> [GameSheetSection] {
        switch phase {
        case .final:
            return [.linescore, .teamStats, .timeline, .winProbability, .boxScore, .injuries]
        case .live:
            return [.linescore, .timeline, .winProbability, .teamStats, .boxScore, .injuries]
        case .upcoming, .cancelled, .postponed:
            return [.injuries, .linescore, .teamStats, .timeline, .winProbability, .boxScore]
        }
    }
}

/// One section of a game sheet: its heading on the page, with at most one
/// accessory, and one card beneath it.
struct GameSheetSectionView<Accessory: View, Content: View>: View {
    let title: String
    let identifier: String
    let accessory: Accessory
    let content: Content

    init(
        _ title: String,
        identifier: String,
        @ViewBuilder accessory: () -> Accessory,
        @ViewBuilder content: () -> Content
    ) {
        self.title = title
        self.identifier = identifier
        self.accessory = accessory()
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Layout.headerToContent) {
            PageSectionHeader(title) {
                accessory
            }
            content
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentCard()
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(identifier)
    }
}

extension GameSheetSectionView where Accessory == EmptyView {
    init(_ title: String, identifier: String, @ViewBuilder content: () -> Content) {
        self.init(title, identifier: identifier, accessory: { EmptyView() }, content: content)
    }
}

// MARK: - Scoreboard

/// Which of a scoreboard's two figures stand out (G2). See
/// `GameDetailView.scoreEmphasis(team:opponent:completed:)`.
struct GameScoreEmphasis: Equatable, Sendable {
    var team: Bool
    var opponent: Bool
}

/// What a game sheet's scoreboard shows between the two crests.
enum GameSheetFigure: Equatable, Sendable {
    /// The score, away first. `leader` is the winner of a finished game,
    /// whose figure is picked out; `nil` while it's on or level.
    case score(away: String, home: String, leader: MatchupSide?)
    /// A game still to come: its start time, and the day period beneath
    /// where the locale writes one.
    case kickoff(value: String, unit: String?)
    /// Nothing: a game that is off.
    case blank
}

/// Everything a game sheet's header says, worked out by the sheet so the
/// scoreboard only lays it out: on the header, and on Share's card.
struct GameSheetHeadline: Equatable, Sendable {
    /// The kicker: "Week 6 · Final".
    var eyebrow: String
    /// Whether the kicker takes the live dot.
    var isLive: Bool
    var figure: GameSheetFigure
    var awayName: String
    var homeName: String
    /// The line under the scoreboard ("Chiefs won", a game's day); `nil`
    /// for none.
    var result: String?
    /// The line of detail: date, channel, venue.
    var detail: String
    /// What VoiceOver reads for the crests, figure and names together.
    var spokenLabel: String
}

/// A game sheet's scoreboard: the kicker, the away crest, the figure and
/// the home crest with each side's name under its crest, then the result
/// and one line of detail. Drawn in the hero palette above it. At
/// accessibility text sizes the figure sits above the two sides, so none
/// of the three is squeezed into a third of the width; there the crests
/// keep their standard size and the figure stops growing at the first
/// accessibility size, so the header leaves room for the page.
///
/// On a sheet each line fades as it scrolls up to the buttons
/// (`fadeFoot`, their foot from the sheet's top edge); `nil`, as on
/// Share's card, leaves the lines alone.
private struct GameSheetScoreboard<Crest: View>: View {
    let headline: GameSheetHeadline
    /// The medium detent's shorter header: the detail keeps to one line.
    let isCompact: Bool
    let fadeFoot: CGFloat?
    let crest: @MainActor (MatchupSide, CGFloat) -> Crest

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// The crests, which scale with the team names under them (B-3).
    @ScaledMetric(relativeTo: .subheadline) private var scaledCrestSize: CGFloat = Theme.Layout.Crest.l

    init(
        headline: GameSheetHeadline,
        isCompact: Bool,
        fadeFoot: CGFloat?,
        @ViewBuilder crest: @escaping @MainActor (MatchupSide, CGFloat) -> Crest
    ) {
        self.headline = headline
        self.isCompact = isCompact
        self.fadeFoot = fadeFoot
        self.crest = crest
    }

    /// The crests' side: scaled with the text up to the largest standard
    /// size, and the standard 48 pt at the accessibility sizes.
    private var crestSize: CGFloat {
        dynamicTypeSize.isAccessibilitySize ? Theme.Layout.Crest.l : scaledCrestSize
    }

    /// The side whose figure is picked out, when one is.
    private var leader: MatchupSide? {
        if case .score(_, _, let leader) = headline.figure {
            return leader
        }
        return nil
    }

    var body: some View {
        VStack(spacing: Theme.Grid.x1) {
            HeroEyebrow(headline.eyebrow, isLive: headline.isLive)
                .fadesUnderButtons(foot: fadeFoot)

            matchup
                // "Chargers 6, Chiefs 22", not loose figures and names.
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(headline.spokenLabel)
                .accessibilityAddTraits(.isHeader)

            if let result = headline.result {
                Text(result)
                    .font(Theme.Typography.headline)
                    .multilineTextAlignment(.center)
                    .fadesUnderButtons(foot: fadeFoot)
            }

            if !headline.detail.isEmpty {
                Text(headline.detail)
                    .font(Theme.Typography.metadata)
                    .heroSecondaryInk()
                    .multilineTextAlignment(.center)
                    .lineLimit(isCompact ? 1 : 3)
                    .fadesUnderButtons(foot: fadeFoot)
            }
        }
        .frame(maxWidth: .infinity)
    }

    @ViewBuilder
    private var matchup: some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(spacing: Theme.Grid.x1) {
                figure
                    // Already a hero's size: it stops at the first
                    // accessibility size, and the lines under it go on.
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                    .fadesUnderButtons(foot: fadeFoot)

                HStack(alignment: .top, spacing: Theme.Grid.x1) {
                    side(.away)
                    side(.home)
                }
                .fadesUnderButtons(foot: fadeFoot)
            }
        } else {
            VStack(spacing: Theme.Grid.half) {
                HStack(alignment: .center, spacing: Theme.Grid.x1) {
                    crest(.away, crestSize)
                    figure
                        .frame(maxWidth: .infinity)
                    crest(.home, crestSize)
                }
                .fadesUnderButtons(foot: fadeFoot)

                HStack(alignment: .firstTextBaseline, spacing: Theme.Grid.x1) {
                    name(.away)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    name(.home)
                        .frame(maxWidth: .infinity, alignment: .trailing)
                }
                .fadesUnderButtons(foot: fadeFoot)
            }
        }
    }

    /// The figure between the crests. A score rolls its digits as a live
    /// game refreshes (X-12).
    @ViewBuilder
    private var figure: some View {
        switch headline.figure {
        case .score(let away, let home, let leader):
            HeroScore(away: away, home: home, leader: leader)
                .scoreTransition(value: Double((Int(away) ?? 0) + (Int(home) ?? 0)))
        case .kickoff(let value, let unit):
            HeroFigure(value, unit: unit)
        case .blank:
            Color.clear
                .frame(height: 0)
        }
    }

    /// One side's crest over its name, at accessibility text sizes.
    private func side(_ side: MatchupSide) -> some View {
        let alignment: HorizontalAlignment = side == .away ? .leading : .trailing
        return VStack(alignment: alignment, spacing: Theme.Grid.half) {
            crest(side, crestSize)
            name(side)
        }
        .frame(maxWidth: .infinity, alignment: Alignment(horizontal: alignment, vertical: .top))
    }

    /// A side's name, the loser's of a finished game in the quieter ink
    /// with its figure.
    @ViewBuilder
    private func name(_ side: MatchupSide) -> some View {
        let label = Text(side == .away ? headline.awayName : headline.homeName)
            .font(Theme.Typography.rowEmphasized)
            .multilineTextAlignment(side == .away ? .leading : .trailing)
            .lineLimit(2)
        if let leader, leader != side {
            label
                .heroSecondaryInk()
        } else {
            label
        }
    }
}

/// Fades a line of a sheet's header out as it scrolls up to the share and
/// close buttons (`GameDetailView.heroLineOpacity(top:foot:)`), by where
/// the line is on screen, so it follows the scroll without the sheet
/// redrawing. A change of opacity only: nothing moves.
private struct FadesUnderButtons: ViewModifier {
    /// The buttons' foot, from the sheet's top edge; `nil` for no fade.
    let foot: CGFloat?

    @ViewBuilder
    func body(content: Content) -> some View {
        if let foot {
            content
                .visualEffect { effect, proxy in
                    effect.opacity(GameDetailView.heroLineOpacity(
                        top: proxy.frame(in: .scrollView(axis: .vertical)).minY,
                        foot: foot
                    ))
                }
        } else {
            content
        }
    }
}

private extension View {
    func fadesUnderButtons(foot: CGFloat?) -> some View {
        modifier(FadesUnderButtons(foot: foot))
    }
}

/// The scoreboard in one line, for the top of a scrolled sheet: the two
/// crests around "LAC 6–22 KC", away first, over where the game stands, on
/// a glass capsule between the share and close buttons.
private struct CompactScoreboard<Crest: View>: View {
    let line: String
    let status: String
    let spokenLabel: String
    let crest: @MainActor (MatchupSide, CGFloat) -> Crest

    @ScaledMetric(relativeTo: .subheadline) private var crestSize: CGFloat = Theme.Layout.Crest.s

    init(
        line: String,
        status: String,
        spokenLabel: String,
        @ViewBuilder crest: @escaping @MainActor (MatchupSide, CGFloat) -> Crest
    ) {
        self.line = line
        self.status = status
        self.spokenLabel = spokenLabel
        self.crest = crest
    }

    var body: some View {
        HStack(spacing: Theme.Grid.x1) {
            crest(.away, crestSize)

            VStack(spacing: 0) {
                Text(line)
                    .font(Theme.Typography.rowFigure)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                if !status.isEmpty {
                    Text(status)
                        .font(Theme.Typography.label)
                        .foregroundStyle(Theme.Palette.metadata)
                        .lineLimit(1)
                }
            }

            crest(.home, crestSize)
        }
        .padding(.horizontal, Theme.Grid.x2)
        .frame(minHeight: Theme.Layout.Control.prominent)
        .chromeGlass(.bar, in: Capsule(), interactive: false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spokenLabel)
        .accessibilityIdentifier("gameDetail.compactScore")
    }
}

/// A chrome button's symbol in its circle, for a control that isn't a
/// `ChromeButton` (a `ShareLink`): the same size, growing with the text.
private struct ChromeGlyph: View {
    let systemImage: String

    @ScaledMetric(relativeTo: .body) private var diameter: CGFloat = Theme.Layout.Control.prominent

    var body: some View {
        Image(systemName: systemImage)
            .font(.body.weight(.semibold))
            .frame(width: diameter, height: diameter)
            .contentShape(.circle)
    }
}

// MARK: - Ambient light

/// The two teams' light on the page under a game sheet's header: the away
/// side's colour from the leading corner and the home side's from the
/// trailing one, each a faint tint that fades out before it reaches the
/// other, so two hues never blend into a third, and both gone within
/// `depth`. A finished game's loser glows at half strength. Nothing under
/// Reduce Transparency; paler under Increase Contrast. Cards cover most of
/// it: it shows in the gutters and behind the headings.
private struct TwoTeamGlow: View {
    let awayHex: String?
    let homeHex: String?
    let winner: MatchupSide?

    @Environment(\.colorScheme) private var colorScheme

    private var settings = AdaptiveSettings()

    /// How far down the page the light reaches.
    private static let depth: CGFloat = 200

    /// Each side's reach, as a share of the page's width: short of the
    /// centre, which stays neutral.
    private static let reach: CGFloat = 0.45

    init(awayHex: String?, homeHex: String?, winner: MatchupSide?) {
        self.awayHex = awayHex
        self.homeHex = homeHex
        self.winner = winner
    }

    /// A side's tint: the page field's in light mode; in dark, a step
    /// lighter than the sheet's raised ground, which a page field would
    /// sink into.
    private func tint(_ hex: String, side: MatchupSide) -> Color {
        let intensity = settings.ambientIntensity
        let field = colorScheme == .dark
            ? TeamColors.field(hex, lightness: 0.24, maxChroma: 0.07 * intensity)
            : Theme.Ambient.pageField(fill: hex, scheme: .light, intensity: intensity)
        let strength: Double = winner == nil || winner == side ? 1 : 0.5
        return Color(hexString: field, opacity: strength)
    }

    private func glow(_ hex: String, side: MatchupSide, radius: CGFloat) -> some View {
        let color = tint(hex, side: side)
        return RadialGradient(
            colors: [color, color.opacity(0)],
            center: side == .away ? .topLeading : .topTrailing,
            startRadius: 0,
            endRadius: radius
        )
    }

    var body: some View {
        if settings.ambientIntensity > 0 {
            GeometryReader { proxy in
                let radius = max(proxy.size.width * Self.reach, 1)
                ZStack {
                    if let awayHex {
                        glow(awayHex, side: .away, radius: radius)
                    }
                    if let homeHex {
                        glow(homeHex, side: .home, radius: radius)
                    }
                }
            }
            .frame(height: Self.depth)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}

// MARK: - Paired accents

/// The two teams' accents where a game sheet sets them side by side (the
/// comparison rows' bars, their legend, the win-probability line), for one
/// colour scheme, as six hex digits. Pure, so the tests drive it.
///
/// Each is the team's accent for a card (`TeamColors.accentHex`). Two that
/// would read as one colour (the 49ers' red beside the Chiefs') are no use
/// as a pair: then the followed team keeps its accent and the opponent
/// takes its alternate colour, where that reads on the card and stands
/// apart from the followed team's; else a neutral grey. Two of different
/// hues but one lightness (a red beside a green) keep their hues, and the
/// opponent's is made darker or lighter. Either way the pair differs in
/// lightness, not in hue alone, so it still reads without colour vision.
struct GameSheetAccents: Equatable, Sendable {
    var team: String
    var opponent: String

    /// Two colours of one family (`sameFamily`) closer in OKLCH lightness
    /// than this read as one colour.
    static let familyLightnessGap = 0.2

    /// The least the two accents differ in OKLCH lightness.
    static let minimumLightnessGap = 0.15

    /// How far past `minimumLightnessGap` a shifted accent aims, so a
    /// colour clipped to what the screen can show still clears it.
    static let lightnessMargin = 0.03

    /// Below this OKLCH chroma a colour is as good as a grey beside a
    /// team colour: its hue no longer sets it apart.
    static let mutedChroma = 0.05

    /// The card surface an accent must read on (`TeamColors.accentHex`).
    static func surfaceHex(scheme: ColorScheme) -> String {
        scheme == .dark ? TeamColors.darkAccentSurfaceHex : TeamColors.lightAccentSurfaceHex
    }

    /// The neutral greys an opponent falls back to, each readable on the
    /// scheme's card, nearest the secondary label's grey first. Spread so
    /// that one of them is `minimumLightnessGap` from any accent.
    static func neutrals(scheme: ColorScheme) -> [String] {
        scheme == .dark ? ["98989D", "C7C7CC", "F2F2F7", "7C7C80"] : ["8A8A8E", "48484A", "1C1C1E"]
    }

    /// How far apart two colours are in OKLCH lightness, 0 to 1; 0 when
    /// either is not a colour.
    static func lightnessGap(_ first: String, _ second: String) -> Double {
        guard let a = TeamColors.oklch(hex: first), let b = TeamColors.oklch(hex: second) else { return 0 }
        return abs(a.lightness - b.lightness)
    }

    /// Whether two colours are of one family: both vivid and within the
    /// kit's blending gap of hue (`TeamColors.maximumBlendHueGap`), or
    /// both muted. A grey beside a vivid colour is not.
    static func sameFamily(_ first: String, _ second: String) -> Bool {
        guard let a = TeamColors.oklch(hex: first), let b = TeamColors.oklch(hex: second) else { return false }
        if min(a.chroma, b.chroma) < mutedChroma {
            return abs(a.chroma - b.chroma) < mutedChroma
        }
        guard let gap = TeamColors.hueGap(first, second) else { return true }
        return gap <= TeamColors.maximumBlendHueGap
    }

    /// Whether two accents would read as one colour side by side: of one
    /// family and close in lightness.
    static func tooClose(_ first: String, _ second: String) -> Bool {
        sameFamily(first, second) && lightnessGap(first, second) < familyLightnessGap
    }

    /// Whether `candidate` can stand in for the opponent's accent beside
    /// `team`: it reads on the card, is not `tooClose`, and differs from
    /// `team` in lightness.
    static func standsApart(_ candidate: String, from team: String, on surface: String) -> Bool {
        guard let contrast = TeamColors.contrastRatio(candidate, surface),
              contrast >= TeamColors.minimumAccentContrast
        else { return false }
        return !tooClose(team, candidate) && lightnessGap(team, candidate) >= minimumLightnessGap
    }

    /// `accent` with its hue kept and its lightness moved away from
    /// `team`'s until the two differ by `minimumLightnessGap`: further the
    /// way it already leans, else the other way, whichever still reads on
    /// the card. `nil` when neither does.
    static func separatingLightness(_ accent: String, from team: String, on surface: String) -> String? {
        guard let color = TeamColors.oklch(hex: accent), let teamColor = TeamColors.oklch(hex: team) else { return nil }
        let step = minimumLightnessGap + lightnessMargin
        let lighter = teamColor.lightness + step
        let darker = teamColor.lightness - step
        let targets = color.lightness >= teamColor.lightness ? [lighter, darker] : [darker, lighter]
        for lightness in targets where lightness > 0 && lightness < 1 {
            let candidate = TeamColors.hex(TeamColors.OKLCH(lightness: lightness, chroma: color.chroma, hue: color.hue))
            if standsApart(candidate, from: team, on: surface) { return candidate }
        }
        return nil
    }

    /// - Parameters:
    ///   - teamFill: the followed team's colour (`TeamColors.fillHex(for:)`).
    ///   - teamAlternate: its alternate colour, or empty.
    ///   - opponentFill: the opponent's colour as the summary gives it;
    ///     `nil` when it gives none, which is drawn in a neutral.
    ///   - opponentAlternate: the opponent's alternate colour, if any.
    ///   - scheme: the colour scheme on screen.
    init(teamFill: String, teamAlternate: String, opponentFill: String?, opponentAlternate: String?, scheme: ColorScheme) {
        let surface = Self.surfaceHex(scheme: scheme)
        let team = TeamColors.accentHex(teamFill, alternate: teamAlternate, on: surface)
        self.team = team

        if let opponentFill, TeamColors.relativeLuminance(hex: opponentFill) != nil {
            let accent = TeamColors.accentHex(opponentFill, alternate: opponentAlternate, on: surface)
            if !Self.tooClose(team, accent) {
                // Apart in hue: keep it, at a lightness of its own.
                if Self.lightnessGap(team, accent) >= Self.minimumLightnessGap {
                    opponent = accent
                    return
                }
                if let shifted = Self.separatingLightness(accent, from: team, on: surface) {
                    opponent = shifted
                    return
                }
            } else if let opponentAlternate, Self.standsApart(opponentAlternate, from: team, on: surface) {
                opponent = opponentAlternate
                return
            }
        }
        let neutrals = Self.neutrals(scheme: scheme)
        opponent = neutrals.first { Self.standsApart($0, from: team, on: surface) } ?? neutrals[neutrals.count - 1]
    }
}

// MARK: - Stat bars

/// The two sides' shares of one statistic, for the pair of bars under its
/// row (G5): each figure over their sum. `team` is the first side given,
/// which the sheet draws leading (the away side), `opponent` the second.
/// Pure, so the tests drive it.
struct StatBarSplit: Equatable, Sendable {
    /// From 0 to 1; the two add up to 1.
    var team: Double
    var opponent: Double

    /// `nil` when either figure isn't a number `value(_:)` reads, either is
    /// negative, or both are zero: no bars beat a misleading pair.
    init?(team: String, opponent: String) {
        guard let teamValue = Self.value(team), let opponentValue = Self.value(opponent),
              teamValue >= 0, opponentValue >= 0
        else { return nil }
        let sum = teamValue + opponentValue
        guard sum > 0, sum.isFinite else { return nil }
        self.team = teamValue / sum
        self.opponent = opponentValue / sum
    }

    /// A box-score figure as a number: "399"; "45%" without its sign;
    /// a clock, "24:18", in seconds; and "15/30" or "15-30" by its first
    /// number (made, of attempted). `nil` for anything else.
    static func value(_ text: String) -> Double? {
        var figure = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if figure.hasSuffix("%") { figure.removeLast() }
        if let colon = figure.firstIndex(of: ":") {
            guard let minutes = Int(figure[..<colon]),
                  let seconds = Int(figure[figure.index(after: colon)...]),
                  minutes >= 0, (0 ..< 60).contains(seconds)
            else { return nil }
            return Double(minutes * 60 + seconds)
        }
        if let separator = figure.firstIndex(where: { $0 == "/" || $0 == "-" }), separator != figure.startIndex {
            figure = String(figure[..<separator])
        }
        guard let value = Double(figure), value.isFinite else { return nil }
        return value
    }
}

/// A statistic's pair of bars (G5): the away side's share in its accent,
/// then the home side's in theirs, side by side across the row.
/// Decorative: the row's figures and its VoiceOver label carry the values.
private struct StatBarPair: View {
    let split: StatBarSplit
    let leadingColor: Color
    let trailingColor: Color

    /// The gap between the two bars.
    private static let gap: CGFloat = Theme.Grid.half

    @ScaledMetric(relativeTo: .caption) private var height: CGFloat = Theme.Grid.x1

    var body: some View {
        GeometryReader { proxy in
            let usable = max(proxy.size.width - Self.gap, 0)
            HStack(spacing: Self.gap) {
                Capsule()
                    .fill(leadingColor)
                    .frame(width: usable * split.team)
                Capsule()
                    .fill(trailingColor)
                    .frame(width: usable * split.opponent)
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}
