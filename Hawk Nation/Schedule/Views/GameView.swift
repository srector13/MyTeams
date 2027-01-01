//
//  GameView.swift
//  Hawk Nation
//
//  Created by Stephen Rector on 1/26/20.
//  Copyright © 2020 Stephen Rector. All rights reserved.
//

import SwiftUI

struct LoadingGameView : View {
    @ScaledMetric(relativeTo: GameView.metricsTextStyle) private var cardWidth = GameView.baseWidth
    @ScaledMetric(relativeTo: GameView.metricsTextStyle) private var cardHeight = GameView.baseHeight

    var body: some View {
        LoadingView()
            .frame(width: cardWidth, height: cardHeight)
    }
}

/// Where a game's card is drawn, which decides how it names the game.
enum GameCardStyle: Equatable, Sendable {
    /// In a team's schedule: the page is the team's, so the card names the
    /// opponent alone ("@ Raiders", "vs Chargers") beside its crest.
    case schedule
    /// On Home, among every favorite's games: the card says whose game it
    /// is ("Chiefs at Dolphins"), the followed team's crest first (H3).
    case home
}

/// What a game's card sits on, which a finished game's neutral card is
/// filled to stand out from.
enum GameCardSurface: Equatable, Sendable {
    /// Straight on the page, as a schedule's rail is: the card surface.
    case page
    /// Inside a content card: the inset surface.
    case inset

    /// A finished game's card.
    var fill: Color {
        self == .page ? Theme.Surface.contentCard : Theme.Surface.insetCard
    }

    /// The status pill on a finished game's card: the other surface, so
    /// it shows on either.
    var pillFill: Color {
        self == .page ? Theme.Surface.insetCard : Theme.Surface.contentCard
    }

    /// `fill` as six hex digits, which a crest's variant is picked against.
    func hex(scheme: ColorScheme) -> String {
        switch self {
        case .page: scheme == .dark ? "1C1C1E" : "FFFFFF"
        case .inset: scheme == .dark ? "2C2C2E" : "F2F2F7"
        }
    }
}

/// A game's card in a schedule's rail, and in Home's This Week.
///
/// The card carries the game's phase. One still to come, or under way, is
/// in the team's colour: the opponent's crest and the status pill (the
/// start, or "Live"), the matchup, and one line reserved on every card for
/// the channel or the live score. One that is over steps back to a neutral
/// surface, its result's letter in the outcome's colour before the score
/// ("W 30–27", team first, F5). Beneath, on every card, two lines: what the
/// game is part of and its date (in a schedule; Home's list already says
/// the day), then its venue; a line the feed left blank is held empty, so
/// every card in a rail is the same height and the rail never has slack
/// under it. What the card says is worked out by `GameCardContent`, which
/// the tests drive.
///
/// The card scales with Dynamic Type; at accessibility sizes, where the
/// schedule is a vertical list, it spans the list's width and its text
/// wraps instead (§5.3).
///
/// What differs by sport — what a level result is called, how a period is
/// named, and whether a live score marks the lead — comes from the
/// league's `LeagueDescriptor`.
struct GameView : View {

    /// A schedule card's width at the default text size, in points: room
    /// for the matchup, the result and a footer line like "Week 4 · Sun,
    /// Oct 4", with the next card peeking in beside it on an iPhone.
    static let baseWidth: CGFloat = 200
    /// A schedule card's height at the default text size, which its
    /// placeholder takes while the schedule loads.
    static let baseHeight: CGFloat = 184

    /// The text style the card's size scales with. The card is mostly
    /// footnote text, which grows faster than body text, so it is scaled
    /// by footnote's ratio to keep up; scaled by body's, the text outgrew
    /// the card at XXXL.
    static let metricsTextStyle: Font.TextStyle = .footnote

    var game: Game
    var team: TeamRef

    /// The in-progress score the team model polls for this game, if any.
    /// Past and future fixtures carry no live score; they render from the
    /// schedule feed's own fields.
    var liveScore: LiveGameScore?

    /// A team page's schedule, or Home. On Home the card takes the width
    /// its row gives it.
    var style: GameCardStyle

    /// What the card sits on: the page, or the inside of a content card.
    var surface: GameCardSurface

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.colorScheme) private var colorScheme

    @ScaledMetric(relativeTo: GameView.metricsTextStyle) private var cardWidth = GameView.baseWidth
    @ScaledMetric(relativeTo: .headline) private var scaledCrestSize: CGFloat = Theme.Layout.Crest.l

    private var settings = AdaptiveSettings()

    // Spelled out: the private settings make the memberwise init private.
    init(
        game: Game,
        team: TeamRef,
        liveScore: LiveGameScore? = nil,
        style: GameCardStyle = .schedule,
        surface: GameCardSurface = .inset
    ) {
        self.game = game
        self.team = team
        self.liveScore = liveScore
        self.style = style
        self.surface = surface
    }

    /// The team's colour as a card draws it: its own in light mode, and
    /// in dark brought into the band every team tile shares, so a navy
    /// card stays visible on black.
    private var teamColors: Theme.TilePalette {
        Theme.TilePalette(
            fillHex: TeamColors.fillHex(for: team),
            scheme: colorScheme,
            intensity: settings.ambientIntensity
        )
    }

    /// A crest's side: it grows with the matchup beside it, but no
    /// further than a hero's, so the largest text sizes keep their room.
    private var crestSize: CGFloat { min(scaledCrestSize, Theme.Layout.Crest.xl) }

    private var league: LeagueDescriptor { team.league.descriptor }

    /// At accessibility text sizes the card fills a list row and sizes to
    /// its text rather than keeping the rail's width.
    private var fillsRow: Bool { dynamicTypeSize.isAccessibilitySize }

    /// The card's own width: a schedule card's, scaled; `nil` where its row
    /// decides (Home, or a list at accessibility sizes).
    private var fixedWidth: CGFloat? {
        style == .schedule && !fillsRow ? cardWidth : nil
    }

    /// Whether the live score carries the lead marker (`LiveCardStyle`).
    private var marksLead: Bool {
        if case .scoreFirst = league.liveCardStyle { return true }
        return false
    }

    var body: some View {
        // Once a minute, so "In 12 min" counts down and a game that has
        // reached its start turns live without waiting for a refresh.
        TimelineView(.everyMinute) { context in
            card(GameCardContent(
                game: game,
                league: team.league,
                liveScore: liveScore,
                now: context.date,
                style: style,
                teamName: team.shortName
            ))
        }
    }

    private func card(_ content: GameCardContent) -> some View {
        let colors: Theme.TilePalette = teamColors
        let inColor: Bool = content.phase.isInTeamColor
        let onHex: String = inColor ? colors.fillHex : surface.hex(scheme: colorScheme)
        return layout(content, colors: colors, inColor: inColor, onHex: onHex)
            .foregroundStyle(inColor ? colors.ink : Color.primary)
            .padding(Theme.Layout.cardPadding)
            .frame(width: fixedWidth, alignment: .topLeading)
            .frame(maxWidth: fixedWidth == nil ? CGFloat.infinity : nil, alignment: .topLeading)
            .background {
                cardBackground(colors: colors, inColor: inColor)
            }
            .clipShape(Theme.Radius.innerShape)
            .overlay {
                // As a team tile's: the rim that keeps a dark fill's edge
                // on a dark page.
                if inColor && colorScheme == .dark {
                    Theme.Radius.innerShape
                        .strokeBorder(colors.ink.opacity(0.2), lineWidth: 1)
                        .allowsHitTesting(false)
                }
            }
    }

    /// The team's colour deepening to its foot with its crest faint in the
    /// corner, or the neutral surface of a game that is over.
    @ViewBuilder
    private func cardBackground(colors: Theme.TilePalette, inColor: Bool) -> some View {
        if inColor {
            ZStack {
                LinearGradient(colors: [colors.fill, colors.foot], startPoint: .top, endPoint: .bottom)

                // Not under Reduce Transparency or Increase Contrast,
                // where the fill is flat.
                if settings.ambientIntensity >= 1 {
                    TeamLogo(team: team, size: 200, forceVariant: .default)
                        .withoutTeamLinks()
                        .opacity(0.1)
                        .saturation(0.1)
                        .contrast(0.5)
                        .offset(x: 56, y: 40)
                        .accessibilityHidden(true)
                }
            }
        } else {
            surface.fill
        }
    }

    // MARK: Layout

    @ViewBuilder
    private func layout(_ content: GameCardContent, colors: Theme.TilePalette, inColor: Bool, onHex: String) -> some View {
        switch style {
        case .schedule:
            VStack(alignment: .leading, spacing: Theme.Grid.x1) {
                HStack(alignment: .top, spacing: Theme.Grid.x1) {
                    HomeOpponentCrest(game: game, league: team.league, size: crestSize, onHex: onHex)
                        .accessibilityHidden(true)
                    Spacer(minLength: 0)
                    pill(content, colors: colors, inColor: inColor)
                }
                titles(content, centred: false)
                footer(footerLines(content), ink: inColor ? colors.ink : Theme.Palette.metadata)
            }
        case .home:
            VStack(alignment: .center, spacing: Theme.Grid.x1) {
                HStack(spacing: 0) {
                    pill(content, colors: colors, inColor: inColor)
                    Spacer(minLength: 0)
                }
                homeCrests(content, onHex: onHex)
                    .accessibilityHidden(true)
                titles(content, centred: true)
                footer(footerLines(content), ink: inColor ? colors.ink : Theme.Palette.metadata)
            }
        }
    }

    /// On Home the followed team's crest first, "vs" or "at", then the
    /// opponent's, each cut out on the card's colour as the hero's are,
    /// the opponent's through the same lookup the hero uses
    /// (`HomeOpponentCrest`, H8).
    private func homeCrests(_ content: GameCardContent, onHex: String) -> some View {
        HStack(spacing: Theme.Grid.x1) {
            CutoutCrest(team: team, size: crestSize, onHex: onHex)
            Text(content.connector)
                .font(Theme.Typography.label)
            HomeOpponentCrest(game: game, league: team.league, size: crestSize, onHex: onHex)
        }
    }

    /// The status pill: on the team's colour a darker shade of it, on a
    /// neutral card the other neutral surface. In a schedule's rail the
    /// pill shares its row with the crest, so a game under way says
    /// "Live" alone and its period goes beneath (`footerLines`).
    private func pill(_ content: GameCardContent, colors: Theme.TilePalette, inColor: Bool) -> some View {
        let tintHex: String = Theme.Ambient.chipTint(fill: colors.fillHex)
        // A rail card is narrow and its footer has the date: a game more
        // than a week off keeps only its time here.
        var text: String = style == .schedule && !fillsRow ? content.railStatus : content.status
        if style == .home, content.phase == .live, let stage = content.liveStage {
            text = "\(content.status) · \(stage)"
        }
        return StatusPill(
            text: text,
            isLive: content.phase == .live,
            fill: inColor ? Color(hexString: tintHex) : surface.pillFill,
            ink: inColor ? Color(hexString: TeamColors.inkHex(on: tintHex)) : Color.primary
        )
    }

    /// The matchup, and the line every card keeps under it.
    private func titles(_ content: GameCardContent, centred: Bool) -> some View {
        VStack(alignment: centred ? .center : .leading, spacing: Theme.Grid.textPair) {
            // One line in a rail, so every card is the same height.
            Text(content.matchup)
                .font(style == .home ? Theme.Typography.rowEmphasized : Theme.Typography.headline)
                .multilineTextAlignment(centred ? .center : .leading)
                .lineLimit(fillsRow ? nil : 1)
                .allowsTightening(true)

            resultSlot(content, centred: centred)
        }
        .frame(maxWidth: .infinity, alignment: centred ? .center : .leading)
    }

    /// The line every card keeps under the matchup (T4): the result, the
    /// live score, or the channel of a game to come; held empty at the same
    /// height where there's nothing to put in it.
    private func resultSlot(_ content: GameCardContent, centred: Bool) -> some View {
        ZStack(alignment: centred ? .center : .leading) {
            // Holds the line's height on every card.
            Text(verbatim: " ")
                .font(Theme.Typography.rowFigureLeading)
                .hidden()
                .accessibilityHidden(true)

            if content.phase == .live, let liveScore {
                liveScoreLine(liveScore)
            } else if content.phase == .final {
                resultText(content)
                    .font(Theme.Typography.rowFigureLeading)
                    .lineLimit(1)
            } else if let line = content.slotLine {
                Text(line)
                    .font(Theme.Typography.metadata)
                    .lineLimit(1)
            }
        }
    }

    /// A finished game's result, team first (F5): its letter in the
    /// outcome's colour, then the score in the card's own ink. The letter
    /// carries the result; the colour only echoes it (G-4). The outcome's
    /// word alone where the feed gave no score.
    private func resultText(_ content: GameCardContent) -> Text {
        guard let outcome = content.outcome, let letter = content.outcomeLetter, let score = content.finalScore else {
            return Text(content.resultLine ?? "")
        }
        let tinted: Text = Text(letter)
            .foregroundStyle(Self.outcomeColor(outcome))
        return Text("\(tinted) \(score)")
    }

    private static func outcomeColor(_ outcome: GameCardContent.Outcome) -> Color {
        switch outcome {
        case .win: Theme.Outcome.win
        case .loss: Theme.Outcome.loss
        case .draw: Theme.Palette.metadata
        }
    }

    /// The live score, team first (F5), its digits rolling as either side
    /// scores (G-5). Under `LiveCardStyle.scoreFirst`, a triangle beside it
    /// says whether the followed team leads or trails.
    private func liveScoreLine(_ liveScore: LiveGameScore) -> some View {
        HStack(spacing: Theme.Grid.half) {
            Text(ScoreLine.score(team: "\(liveScore.score)", opponent: "\(liveScore.opponentScore)"))
                .font(Theme.Typography.rowFigureLeading)
                .lineLimit(1)
                .scoreTransition(value: Double(liveScore.score + liveScore.opponentScore))

            if marksLead, liveScore.score != liveScore.opponentScore {
                leadMarker(leading: liveScore.score > liveScore.opponentScore)
            }
        }
    }

    /// Leading or trailing, told by the triangle's direction and a spoken
    /// label rather than green against red (G-4). Drawn in the card's ink,
    /// which reads on any team colour where green or red may not.
    private func leadMarker(leading: Bool) -> some View {
        Image(systemName: leading ? "arrowtriangle.up.fill" : "arrowtriangle.down.fill")
            .font(Theme.Typography.pill)
            .symbolRenderingMode(.hierarchical)
            .accessibilityLabel(leading ? "Leading" : "Trailing")
    }

    // MARK: Footer

    /// The card's two lines of detail. A game under way in a schedule's
    /// rail leads with its period, which the pill has no room for.
    private func footerLines(_ content: GameCardContent) -> [String] {
        guard style == .schedule, content.phase == .live, let stage = content.liveStage else {
            return content.footerLines
        }
        return [stage] + content.footerLines
    }

    /// What the game is part of and its date on one line, its venue on the
    /// next. In a rail both lines are kept, empty or not, so the cards are
    /// one height; in a list each wraps and a missing one is left out.
    private func footer(_ lines: [String], ink: Color) -> some View {
        let shown: [String] = fillsRow
            ? lines
            : [lines.first ?? " ", lines.count > 1 ? lines[1] : " "]
        return VStack(alignment: .leading, spacing: Theme.Grid.textPair) {
            ForEach(Array(shown.enumerated()), id: \.offset) { _, line in
                Text(line)
                    .lineLimit(fillsRow ? nil : 1)
            }
        }
        .font(Theme.Typography.metadata)
        .foregroundStyle(ink)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// The card's status: the start ("Today 7:00 PM", "In 12 min"), "Live"
/// beside a dot, "Final", or the cancellation. Drawn in the `ink` that
/// reads on its `fill`, whatever the card's own colour.
private struct StatusPill: View {
    let text: String
    let isLive: Bool
    let fill: Color
    let ink: Color

    var body: some View {
        HStack(spacing: Theme.Grid.half) {
            if isLive {
                // In the pill's ink: a red dot would vanish on a red
                // team's pill. The word says it too: never colour alone
                // (G-4).
                LiveDot(color: ink)
            }
            Text(text)
                .font(Theme.Typography.pill)
                .lineLimit(1)
        }
        .foregroundStyle(ink)
        .padding(.horizontal, Theme.Grid.x1)
        .padding(.vertical, Theme.Grid.half)
        .background(fill, in: Theme.Radius.badgeShape)
    }
}

// MARK: - Content

/// What a game's card says about it at a moment, worked out from the
/// schedule feed's fields alone so the tests can check it. Every optional
/// is `nil`, and every detail row left out, where the feed gave nothing to
/// show: the European soccer feeds often carry no channel, and some no
/// venue or period.
struct GameCardContent: Equatable {
    enum Phase: Equatable {
        case upcoming, live, final, cancelled, postponed

        /// Whether a card in this phase is drawn in the team's colour: a
        /// game to come or under way. One that is over, or off, steps back
        /// to a neutral surface.
        var isInTeamColor: Bool {
            self == .upcoming || self == .live
        }
    }

    enum Outcome: Equatable {
        case win, loss, draw
    }

    /// A fact for the card's footer.
    struct Detail: Equatable {
        enum Kind: Hashable {
            /// A cup tie's competition, the week, or the season stage; on
            /// Home, else the league.
            case competition
            /// The day the game is (or was) played, in a schedule.
            case date
            /// The channel of a game under way; one to come has it in the
            /// result line.
            case broadcast
            case venue
        }

        var kind: Kind
        var text: String
    }

    /// How long before the start the pill counts down in minutes.
    static let countdownWindow: TimeInterval = 60 * 60

    var phase: Phase
    /// The pill's text: the start, with its time ("Sun 3:25 PM", "Oct 14
    /// · 3:25 PM"), "Live", "Final", or the cancellation. The only place
    /// the card gives the time (T4).
    var status: String
    /// "Home", "Away" or "Neutral".
    var side: String
    var opponent: String
    /// Under the crests: "@ Raiders" or "vs Chargers" in a schedule, the
    /// opponent alone; "Chiefs at Dolphins" or "Sporting vs Salt Lake" on
    /// Home, the followed team first (H3).
    var matchup: String
    /// "vs" at home or a neutral site, "at" away: between Home's crests.
    var connector: String
    var outcome: Outcome?
    /// "Win", "Loss", or the league's `drawLabel`.
    var outcomeLabel: String?
    /// The final score, the team's first (F5): "24–10" for a win, "10–24"
    /// for a loss.
    var finalScore: String?
    /// The result's letter: "W", "L", or the first of the league's
    /// `drawLabel` ("T", "D"); `nil` before a result.
    var outcomeLetter: String?
    /// The result's letter and the score, team first: "W 24–10", "L 0–4",
    /// "T 20–20". Just the outcome's word where the feed gave no score.
    var resultLine: String?
    /// "2nd Quarter · 14:14", "Halftime", "5th Inning".
    var liveStage: String?
    /// The line reserved under the matchup on every card (T4): the result
    /// once it's final, the channel of a game to come; `nil` while it's
    /// live (the card draws the live score there) or where there's
    /// nothing to say, when the line is held empty.
    var slotLine: String?
    /// The footer's facts, in order.
    var details: [Detail]

    init(
        game: Game,
        league: LeagueID,
        liveScore: LiveGameScore? = nil,
        now: Date = Date(),
        calendar: Calendar = .autoupdatingCurrent,
        style: GameCardStyle = .schedule,
        teamName: String = ""
    ) {
        let descriptor = league.descriptor
        let phase = Self.phase(of: game, now: now, liveScore: liveScore)
        self.phase = phase
        side = Self.side(of: game)
        let opponent = game.opponent.isEmpty ? "TBD" : game.opponent
        self.opponent = opponent

        let isAway = !game.gameHome && !game.neutralSite
        let connector = isAway ? "at" : "vs"
        self.connector = connector
        let name = teamName.trimmingCharacters(in: .whitespaces)
        switch style {
        case .schedule:
            matchup = "\(isAway ? "@" : "vs") \(opponent)"
        case .home:
            matchup = name.isEmpty ? "\(connector) \(opponent)" : "\(name) \(connector) \(opponent)"
        }

        let outcome = Self.outcome(of: game)
        self.outcome = outcome
        outcomeLabel = outcome.map { outcome -> String in
            switch outcome {
            case .win: return "Win"
            case .loss: return "Loss"
            case .draw: return descriptor.drawLabel
            }
        }
        let finalScore = Self.finalScore(of: game, outcome: outcome)
        self.finalScore = finalScore
        let outcomeLetter: String? = outcome.map { outcome -> String in
            switch outcome {
            case .win: return "W"
            case .loss: return "L"
            case .draw: return String(descriptor.drawLabel.prefix(1)).uppercased()
            }
        }
        self.outcomeLetter = outcomeLetter
        let resultLine: String? = outcome.map { outcome -> String in
            let word: String
            switch outcome {
            case .win: word = "Win"
            case .loss: word = "Loss"
            case .draw: word = descriptor.drawLabel
            }
            guard finalScore != nil else { return word }
            return ScoreLine.result(outcomeLetter ?? "", team: game.score, opponent: game.opponentScore)
        }
        self.resultLine = resultLine
        liveStage = phase == .live ? Self.liveStage(of: game, league: descriptor) : nil

        let hasDate = !game.date.isEmpty
        let broadcast = Self.broadcast(of: game)
        switch phase {
        case .upcoming:
            status = hasDate ? Self.cardStartLabel(for: game.dateAsDate, now: now, calendar: calendar) : "TBD"
            slotLine = broadcast
        case .live:
            status = "Live"
            slotLine = nil
        case .final:
            status = "Final"
            slotLine = resultLine
        case .cancelled:
            status = "Cancelled"
            slotLine = nil
        case .postponed:
            status = "Postponed"
            slotLine = nil
        }

        var details: [Detail] = []
        let competition = Self.competitionLabel(of: game, league: league)
        switch style {
        case .schedule:
            if let competition {
                details.append(Detail(kind: .competition, text: competition))
            }
            // A schedule runs over months: each card says its day. A game
            // under way is today's.
            if hasDate, phase != .live {
                details.append(Detail(kind: .date, text: Self.fullDate(of: game.dateAsDate, now: now, calendar: calendar)))
            }
        case .home:
            // Home mixes the favorites' leagues, so a league game names
            // its league; the strip above already says the day.
            details.append(Detail(kind: .competition, text: competition ?? descriptor.displayName))
        }
        // Under way, the result line holds the score: the channel goes
        // here instead.
        if phase == .live, let broadcast {
            details.append(Detail(kind: .broadcast, text: broadcast))
        }
        if let venue = Self.venue(of: game) {
            details.append(Detail(kind: .venue, text: venue))
        }
        self.details = details
    }

    /// The footer as drawn: what the game is part of, its date and (while
    /// it's live) its channel on one line — "Week 4 · Sun, Oct 4" — and
    /// the venue on the next. No line where the feed gave nothing.
    var footerLines: [String] {
        let facts = details.filter { $0.kind != .venue }.map(\.text)
        var lines: [String] = []
        if !facts.isEmpty {
            lines.append(facts.joined(separator: " · "))
        }
        if let venue = details.first(where: { $0.kind == .venue }) {
            lines.append(venue.text)
        }
        return lines
    }

    // MARK: Rules

    /// Where the game stands. A game past its start that isn't marked
    /// finished counts as live, as the schedule always has; so does one the
    /// team model is polling a live score for.
    static func phase(of game: Game, now: Date, liveScore: LiveGameScore? = nil) -> Phase {
        if game.cancelled { return .cancelled }
        if game.postponed { return .postponed }
        if game.completed { return .final }
        if liveScore != nil { return .live }
        // An unreadable date leaves `dateAsDate` at the moment of parsing,
        // which would otherwise read as live forever.
        if !game.date.isEmpty, game.dateAsDate <= now { return .live }
        return .upcoming
    }

    /// "Neutral" at a neutral site, else "Home" or "Away".
    static func side(of game: Game) -> String {
        if game.neutralSite { return "Neutral" }
        return game.gameHome ? "Home" : "Away"
    }

    /// Win, loss or draw for a finished game; `nil` before then, or when a
    /// finished game's feed has published no score (nothing says who won).
    static func outcome(of game: Game) -> Outcome? {
        guard game.completed, !game.cancelled, !game.postponed else { return nil }
        if game.gameWin { return .win }
        if game.isDraw { return .draw }
        guard !game.score.isEmpty, !game.opponentScore.isEmpty else { return nil }
        return .loss
    }

    /// The final score with the team's figure first (F5): "24–10" for a
    /// win, "10–24" for a loss; `nil` before a result or without both
    /// figures.
    static func finalScore(of game: Game, outcome: Outcome?) -> String? {
        guard outcome != nil, !game.score.isEmpty, !game.opponentScore.isEmpty else { return nil }
        return ScoreLine.score(team: game.score, opponent: game.opponentScore)
    }

    /// The period and clock of a game in progress: "2nd Quarter · 14:14",
    /// "2nd Half · 67'", "OT · 3:12", "5th Inning", or "Halftime". `nil`
    /// when the feed gives no period, as before the first is under way.
    static func liveStage(of game: Game, league: LeagueDescriptor) -> String? {
        if game.gameHalftime { return "Halftime" }
        var period = league.liveCardPeriodLabel(game.gamePeriod)
        // Innings go unnamed in the linescore, but the card can say which.
        if period.isEmpty, league.kind == .baseball, let inning = Int(game.gamePeriod), inning > 0 {
            period = "\(ordinalString(inning)) Inning"
        }
        guard !period.isEmpty else { return nil }
        // Baseball keeps no clock; its feeds' "0:00" means nothing.
        let clock = league.kind == .baseball ? "" : game.gameClock
        return clock.isEmpty ? period : "\(period) · \(clock)"
    }

    /// The pill's start for a game still to come: "In 25 min" inside the
    /// hour, "Today 7:00 PM", "Tomorrow 1:00 PM", "Sun 3:25 PM" within the
    /// week, then "Oct 12". Times in `calendar`'s zone and locale.
    static func startLabel(for start: Date, now: Date, calendar: Calendar = .autoupdatingCurrent) -> String {
        let untilStart = start.timeIntervalSince(now)
        if untilStart > 0, untilStart < countdownWindow {
            let minutes = max(1, Int((untilStart / 60).rounded(.up)))
            return "In \(minutes) min"
        }

        let time = timeLabel(of: start, calendar: calendar)
        if calendar.isDate(start, inSameDayAs: now) {
            return "Today \(time)"
        }
        let days = calendar.dateComponents(
            [.day], from: calendar.startOfDay(for: now), to: calendar.startOfDay(for: start)
        ).day ?? 0
        if days == 1 {
            return "Tomorrow \(time)"
        }
        let style = formatStyle(calendar)
        if days > 1, days < 7 {
            return "\(start.formatted(style.weekday(.abbreviated))) \(time)"
        }
        return start.formatted(style.month(.abbreviated).day())
    }

    /// The card's pill for a game still to come: `startLabel`, with the
    /// start time added where that leaves it out ("Oct 14 · 3:25 PM"), so
    /// the time is always in the pill and only there (T4). The countdown
    /// inside the hour stands alone.
    static func cardStartLabel(for start: Date, now: Date, calendar: Calendar = .autoupdatingCurrent) -> String {
        let label = startLabel(for: start, now: now, calendar: calendar)
        let untilStart = start.timeIntervalSince(now)
        if untilStart > 0, untilStart < countdownWindow { return label }
        let time = timeLabel(of: start, calendar: calendar)
        return label.hasSuffix(time) ? label : "\(label) · \(time)"
    }

    /// The pill in a schedule's rail, where the card is narrow and its
    /// footer gives the date: a far-off start's "Oct 14 · 3:25 PM" is cut
    /// to its time, "3:25 PM". Every other status stands as it is.
    var railStatus: String {
        guard phase == .upcoming, let separator = status.range(of: " · ") else { return status }
        return String(status[separator.upperBound...])
    }

    /// The start time alone, "3:25 PM", in `calendar`'s zone and locale.
    static func timeLabel(of date: Date, calendar: Calendar = .autoupdatingCurrent) -> String {
        date.formatted(formatStyle(calendar).hour().minute())
    }

    /// "Sun, Oct 12", with the year when it isn't `now`'s: "Sat, Jan 2, 2027".
    static func fullDate(of date: Date, now: Date, calendar: Calendar = .autoupdatingCurrent) -> String {
        var style = formatStyle(calendar).weekday(.abbreviated).month(.abbreviated).day()
        if calendar.component(.year, from: date) != calendar.component(.year, from: now) {
            style = style.year()
        }
        return date.formatted(style)
    }

    /// `fullDate` and the start time: "Sun, Oct 12 · 3:25 PM".
    static func fullStart(of date: Date, now: Date, calendar: Calendar = .autoupdatingCurrent) -> String {
        "\(fullDate(of: date, now: now, calendar: calendar)) · \(timeLabel(of: date, calendar: calendar))"
    }

    /// What the game is part of, where the team's league alone doesn't say:
    /// a cup tie's competition ("FA Cup", "Champions League"), a football
    /// week ("Week 3"), or a preseason or postseason game. `nil` for an
    /// ordinary league game, and never an ESPN path.
    static func competitionLabel(of game: Game, league: LeagueID) -> String? {
        if let competition = game.competition, competition != league {
            if let name = competition.cupDisplayName { return name }
            let named = game.leagueName.trimmingCharacters(in: .whitespacesAndNewlines)
            if !named.isEmpty { return named }
            return LeagueDescriptor.known[competition]?.displayName
        }
        let kind = league.descriptor.kind
        if kind == .football {
            let week = game.weekText.trimmingCharacters(in: .whitespacesAndNewlines)
            if !week.isEmpty { return week }
        }
        // The soccer feeds put their own season ids in `seasonType`.
        guard kind != .soccer else { return nil }
        switch game.seasonType {
        case 1: return "Preseason"
        case 3: return "Postseason"
        default: return nil
        }
    }

    /// The channel, or `nil` where the feed named none (the parser's "TBD").
    static func broadcast(of game: Game) -> String? {
        let channel = game.channel.trimmingCharacters(in: .whitespacesAndNewlines)
        return channel.isEmpty || channel == "TBD" ? nil : channel
    }

    static func venue(of game: Game) -> String? {
        let venue = game.location.trimmingCharacters(in: .whitespacesAndNewlines)
        return venue.isEmpty ? nil : venue
    }

    /// Dates in `calendar`'s zone and locale.
    fileprivate static func formatStyle(_ calendar: Calendar) -> Date.FormatStyle {
        var style = Date.FormatStyle()
        style.calendar = calendar
        style.timeZone = calendar.timeZone
        style.locale = calendar.locale ?? .autoupdatingCurrent
        return style
    }
}

// MARK: - Agenda

/// A game as one row of a team's full schedule, the dated list
/// (`AgendaRow`): the day, the two sides away over home with their scores,
/// and the game's status. Worked out from the schedule feed's fields alone,
/// as `GameCardContent` is, so the tests can check it.
struct ScheduleAgendaContent: Equatable, Sendable {
    /// Over the day's number: the month, "Oct", since a season runs over
    /// several; "Today" on the day.
    var dayLabel: String
    /// The day of the month, "18"; a dash where the feed gave no date.
    var dayNumber: String
    var isToday: Bool
    /// The two sides, away first. Once there are scores the side ahead, or
    /// the winner, is the one picked out (both, level); before then the
    /// followed team is.
    var away: MatchupLine
    var home: MatchupLine
    /// The start time, "Final", "Live", or that the game is off.
    var status: String
    /// Beneath it: the weekday and channel of a game to come ("Mon ·
    /// NBC"), a live game's period, what a finished game was part of
    /// ("Week 6"); `nil` with nothing to say.
    var statusDetail: String?
    /// The followed team's result, once there is one.
    var outcome: Record.Outcome?
    var isLive: Bool
    /// Whether the followed team is the home side: the second line.
    var teamIsHome: Bool

    init(
        game: Game,
        teamName: String,
        league: LeagueID,
        liveScore: LiveGameScore? = nil,
        now: Date = Date(),
        calendar: Calendar = .autoupdatingCurrent
    ) {
        let phase = GameCardContent.phase(of: game, now: now, liveScore: liveScore)
        let style = GameCardContent.formatStyle(calendar)
        let hasDate = !game.date.isEmpty
        let start = game.dateAsDate
        let today = hasDate && calendar.isDate(start, inSameDayAs: now)

        isToday = today
        if !hasDate {
            dayLabel = "TBD"
            dayNumber = "–"
        } else {
            dayLabel = today ? "Today" : start.formatted(style.month(.abbreviated))
            dayNumber = start.formatted(style.day())
        }

        // The sides' scores, the followed team's first, once there are any.
        var scores: (team: String, opponent: String)? = nil
        var teamAhead = false
        var opponentAhead = false
        var outcome: Record.Outcome? = nil
        switch phase {
        case .final:
            if !game.score.isEmpty, !game.opponentScore.isEmpty {
                scores = (game.score, game.opponentScore)
            }
            switch GameCardContent.outcome(of: game) {
            case .win:
                outcome = .win
                teamAhead = true
            case .loss:
                outcome = .loss
                opponentAhead = true
            case .draw:
                outcome = .draw
            case nil:
                break
            }
        case .live:
            if let liveScore {
                scores = ("\(liveScore.score)", "\(liveScore.opponentScore)")
                teamAhead = liveScore.score > liveScore.opponentScore
                opponentAhead = liveScore.score < liveScore.opponentScore
            }
        case .upcoming, .cancelled, .postponed:
            break
        }
        self.outcome = outcome
        isLive = phase == .live

        let level = !teamAhead && !opponentAhead
        let name = teamName.trimmingCharacters(in: .whitespaces)
        let teamLine = MatchupLine(
            name: name,
            score: scores?.team,
            // Before a game the followed team is the one picked out.
            isEmphasized: scores == nil || teamAhead || level
        )
        let opponentLine = MatchupLine(
            name: game.opponent.isEmpty ? "TBD" : game.opponent,
            score: scores?.opponent,
            isEmphasized: scores != nil && (opponentAhead || level)
        )
        teamIsHome = game.gameHome
        away = game.gameHome ? opponentLine : teamLine
        home = game.gameHome ? teamLine : opponentLine

        switch phase {
        case .upcoming:
            status = hasDate ? GameCardContent.timeLabel(of: start, calendar: calendar) : "TBD"
            var parts: [String] = []
            if hasDate, !today {
                parts.append(start.formatted(style.weekday(.abbreviated)))
            }
            if let broadcast = GameCardContent.broadcast(of: game) {
                parts.append(broadcast)
            }
            statusDetail = parts.isEmpty ? nil : parts.joined(separator: " · ")
        case .live:
            status = "Live"
            statusDetail = GameCardContent.liveStage(of: game, league: league.descriptor)
        case .final:
            status = "Final"
            statusDetail = GameCardContent.competitionLabel(of: game, league: league)
        case .cancelled:
            status = "Cancelled"
            statusDetail = nil
        case .postponed:
            status = "Postponed"
            statusDetail = nil
        }
    }
}

extension LeagueID {
    /// The short name a schedule card gives a cup in some league's
    /// `LeagueDescriptor.cupCompetitions`, or `nil` for any other league.
    var cupDisplayName: String? {
        guard sport == "soccer" else { return nil }
        switch league {
        case "usa.open": return "U.S. Open Cup"
        case "concacaf.leagues.cup": return "Leagues Cup"
        case "concacaf.champions": return "Champions Cup"
        case "eng.fa": return "FA Cup"
        case "eng.league_cup": return "EFL Cup"
        case "uefa.champions": return "Champions League"
        case "uefa.europa": return "Europa League"
        case "uefa.europa.conf": return "Conference League"
        case "esp.copa_del_rey": return "Copa del Rey"
        case "ger.dfb_pokal": return "DFB-Pokal"
        case "ita.coppa_italia": return "Coppa Italia"
        case "fra.coupe_de_france": return "Coupe de France"
        case "eng.w.fa": return "FA Cup"
        case "eng.w.league_cup": return "League Cup"
        case "uefa.wchampions": return "Champions League"
        default: return nil
        }
    }
}

extension Game {
    /// The card read as one line for VoiceOver: the opponent, home, away or
    /// neutral, the date, then the result (the team's score first), the
    /// live score and period, or the start time and channel. `drawLabel` is
    /// what the league calls a level result; `league`, when given, names
    /// the live period.
    func accessibilitySummary(drawLabel: String, liveScore: LiveGameScore?, league: LeagueDescriptor? = nil) -> String {
        var parts = [opponent, GameCardContent.side(of: self).lowercased(), date]
        if cancelled {
            parts.append("Cancelled")
        } else if postponed {
            parts.append("Postponed")
        } else if completed {
            let outcome = gameWin ? "Win" : isDraw ? drawLabel : "Loss"
            parts.append("\(outcome), \(score) to \(opponentScore)")
        } else if GameCardContent.phase(of: self, now: Date(), liveScore: liveScore) == .live {
            if let liveScore {
                // The card's lead marker, spoken (G-4): the card's label
                // replaces its children's, the marker's included.
                let standing = liveScore.score > liveScore.opponentScore ? "leading, "
                    : liveScore.score < liveScore.opponentScore ? "trailing, " : ""
                parts.append("Live, \(standing)\(liveScore.score) to \(liveScore.opponentScore)")
            } else {
                parts.append("Live")
            }
            if let league, let stage = GameCardContent.liveStage(of: self, league: league) {
                parts.append(stage)
            }
        } else {
            parts.append(time)
            parts.append(GameCardContent.broadcast(of: self) ?? "")
        }
        return parts.filter { !$0.isEmpty }.joined(separator: ", ")
    }
}
