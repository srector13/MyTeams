//
//  GameStoryView.swift
//  Hawk Nation
//
//  Created by Stephen Rector on 10/8/26.
//  Copyright © 2026 Stephen Rector. All rights reserved.
//

import Charts
import SwiftUI

// A game sheet's "story" (R-2), from the summary the sheet already polls:
// the scoring timeline, the followed team's win probability, and each
// team's injury report. Each is a section of its own (`GameSheetSectionView`:
// a heading on the page over one card), which the sheet orders by the
// game's phase and leaves out when the summary carries none of it.

// MARK: - Timeline

/// The timeline's section: the latest scoring plays (in soccer, goals and
/// cards), with the rest behind "Show all".
///
/// A row naming a player the sheet's own tables list opens their sheet
/// through `onPlayer` (C-6); `player` resolves the athlete id.
struct GameTimelineSection: View {
    let story: GameStory
    let league: LeagueDescriptor
    var player: (String) -> GameSheetPlayer? = { _ in nil }
    var onPlayer: ((GameSheetPlayer) -> Void)? = nil

    /// How many of a timeline's latest events show before "Show all" (G3).
    nonisolated static let collapsedCount = 5

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showsAllEvents = false

    /// The events a timeline of `events` shows: the latest `limit` while
    /// collapsed, and every one once expanded or when there are no more
    /// than `limit` (G3).
    nonisolated static func visibleEvents(
        _ events: [TimelineEvent],
        showsAll: Bool,
        limit: Int = GameTimelineSection.collapsedCount
    ) -> [TimelineEvent] {
        guard !showsAll, events.count > limit else { return events }
        return Array(events.suffix(limit))
    }

    /// Whether a timeline row shows the points a score added ("+7"): only
    /// where one score can be worth more than one, so not a soccer goal or
    /// a hockey goal, whose "+1" said nothing (G6).
    nonisolated static func showsPointDeltas(_ kind: SportKind) -> Bool {
        kind != .soccer && kind != .hockey
    }

    /// "Show all 11" while collapsed, "Show fewer" once expanded.
    private var toggleTitle: String {
        showsAllEvents ? "Show fewer" : "Show all \(story.timeline.count)"
    }

    private var shownEvents: [TimelineEvent] {
        Self.visibleEvents(story.timeline, showsAll: showsAllEvents)
    }

    var body: some View {
        GameSheetSectionView("Timeline", identifier: "gameDetail.section.timeline") {
            if story.timeline.count > Self.collapsedCount {
                // Expands in place, so no chevron: that is for a link
                // that opens another screen (F6).
                HeaderLink(toggleTitle, showsChevron: false, identifier: "gameDetail.timeline.toggle") {
                    withAnimation(Theme.Motion.animation(Theme.Motion.stateChange, reduceMotion: reduceMotion)) {
                        showsAllEvents.toggle()
                    }
                }
            }
        } content: {
            rows
        }
    }

    private var rows: some View {
        let events = shownEvents
        return VStack(alignment: .leading, spacing: 0) {
            ForEach(events) { event in
                eventRow(event)
                    .padding(.vertical, Theme.Grid.x1)
                    .frame(maxWidth: .infinity, minHeight: Theme.Layout.Row.double, alignment: .leading)
                    .opensPlayerSheet(event.athleteIDs.lazy.compactMap(player).first, onPlayer: onPlayer)

                if event.id != events.last?.id {
                    Divider()
                }
            }
        }
        .padding(.horizontal, Theme.Layout.cardPadding)
        .padding(.vertical, Theme.Grid.x1)
    }

    /// Soccer's one-line goal or card (G6); every other sport's scoring
    /// play with its period, clock and the feed's description.
    @ViewBuilder
    private func eventRow(_ event: TimelineEvent) -> some View {
        let abbreviation = story.abbreviation(teamID: event.teamID)
        if league.kind == .soccer {
            SoccerEventRow(line: SoccerEventLine(event: event, teamAbbreviation: abbreviation))
        } else {
            TimelineRow(
                event: event,
                periodLabel: periodLabel(event),
                teamAbbreviation: abbreviation,
                showsPoints: Self.showsPointDeltas(league.kind)
            )
        }
    }

    /// The feed's period name, or the league's; soccer's minute says enough.
    private func periodLabel(_ event: TimelineEvent) -> String {
        if !event.periodLabel.isEmpty { return event.periodLabel }
        guard league.kind != .soccer, event.period > 0 else { return "" }
        return league.liveCardPeriodLabel(String(event.period))
    }
}

// MARK: - Injuries

/// The injuries' section: each team's report behind its name, closed until
/// asked for. `reports` are the teams with anyone on theirs.
struct GameInjuriesSection: View {
    let reports: [TeamInjuries]

    var body: some View {
        GameSheetSectionView("Injuries", identifier: "gameDetail.section.injuries") {
            VStack(alignment: .leading, spacing: 0) {
                ForEach(reports) { report in
                    DisclosureGroup {
                        VStack(alignment: .leading, spacing: 0) {
                            ForEach(report.injuries) { injury in
                                InjuryRow(injury: injury)
                            }
                        }
                    } label: {
                        Text("\(report.name) (\(report.injuries.count))")
                            .font(Theme.Typography.groupLabel)
                            .foregroundStyle(Color.primary)
                            .multilineTextAlignment(.leading)
                            .frame(minHeight: Theme.Layout.Row.single)
                    }
                    .tint(Theme.Palette.link)
                    .accessibilityIdentifier("gameDetail.injuries.\(report.id)")

                    if report.id != reports.last?.id {
                        Divider()
                    }
                }
            }
            .padding(.horizontal, Theme.Layout.cardPadding)
            .padding(.vertical, Theme.Grid.x1)
        }
    }
}

// MARK: - Rows

/// The running score after an event as the sheet's scoreboard reads it,
/// the away side's first with an en dash: "7–10"; `nil` for an event with
/// no score (a card).
func awayFirstRunningScore(_ event: TimelineEvent) -> String? {
    guard let home = event.homeScore, let away = event.awayScore else { return nil }
    return "\(away)\(ScoreLine.separator)\(home)"
}

/// One scoring play: the team, period and clock, what happened, and the
/// score after, the away side's first.
private struct TimelineRow: View {
    let event: TimelineEvent
    let periodLabel: String
    let teamAbbreviation: String
    /// Whether to show the points the play added. See
    /// `GameTimelineSection.showsPointDeltas(_:)`.
    let showsPoints: Bool

    private var when: String {
        [periodLabel, event.clock].filter { !$0.isEmpty }.joined(separator: " · ")
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Grid.x1) {
            VStack(alignment: .leading, spacing: Theme.Grid.textPair) {
                Text([teamAbbreviation, when].filter { !$0.isEmpty }.joined(separator: " · "))
                    .font(Theme.Typography.metadata)
                    .foregroundStyle(Theme.Palette.metadata)
                Text(event.text)
                    .font(Theme.Typography.row)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if let score = awayFirstRunningScore(event) {
                VStack(alignment: .trailing, spacing: Theme.Grid.textPair) {
                    Text(score)
                        .font(Theme.Typography.rowFigure)
                    if showsPoints, let points = event.points, points > 0 {
                        Text("+\(points)")
                            .font(Theme.Typography.label)
                            .monospacedDigit()
                            .foregroundStyle(Theme.Palette.metadata)
                    }
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// One soccer event as its timeline line reads it (G6): the minute, a
/// glyph for the goal or card, the player in bold, a caption ("Assist
/// Andy Nájar · NSH", "Header · assist … · NSH", "Yellow card · NSH") and,
/// for a goal, the running score with the away side's first, as the
/// sheet's scoreboard reads. ESPN's long commentary is left out. Pure, so
/// the tests drive it.
struct SoccerEventLine: Equatable {
    enum Glyph: Equatable {
        case goal
        case yellowCard
        case redCard
    }

    /// "10′", "90+5′"; empty when the feed gives no clock.
    var minute: String
    var glyph: Glyph
    /// The scorer or the booked player, or what happened when the feed
    /// names no one.
    var title: String
    /// The goal's kind and assist, or the card, then the team; empty when
    /// there is none of those.
    var caption: String
    /// The score after a goal, the away side's first: "0–1". `nil` for a
    /// card.
    var score: String?

    init(event: TimelineEvent, teamAbbreviation: String) {
        minute = TimelineEvent.soccerMinute(event.clock)
        let what: String
        switch event.kind {
        case .score:
            glyph = .goal
            what = "Goal"
        case .yellowCard:
            glyph = .yellowCard
            what = "Yellow card"
        case .redCard:
            glyph = .redCard
            what = "Red card"
        }
        let names = event.athleteNames
        let named = names.first ?? ""
        title = named.isEmpty ? what : named

        var parts: [String] = []
        if event.kind == .score {
            if !event.detail.isEmpty { parts.append(event.detail) }
            // The second participant of a goal is its assist; an own goal
            // has none.
            if event.detail != "Own goal", names.count > 1 {
                parts.append(parts.isEmpty ? "Assist \(names[1])" : "assist \(names[1])")
            }
        } else if !named.isEmpty {
            // The glyph's colour is not the only cue (D-6).
            parts.append(what)
        }
        let team = teamAbbreviation.trimmingCharacters(in: .whitespaces)
        if !team.isEmpty { parts.append(team) }
        caption = parts.joined(separator: " · ")
        score = event.kind == .score ? awayFirstRunningScore(event) : nil
    }

    /// What VoiceOver reads: "Goal, minute 10, Hany Mukhtar, Assist Andy
    /// Nájar · NSH, 0–1".
    var accessibilityText: String {
        let word: String = switch glyph {
        case .goal: "Goal"
        case .yellowCard: "Yellow card"
        case .redCard: "Red card"
        }
        let spokenMinute = minute.isEmpty ? "" : "minute \(minute.replacingOccurrences(of: "\u{2032}", with: ""))"
        let head = title == word ? [word, spokenMinute] : [word, spokenMinute, title]
        return (head + [caption, score ?? ""])
            .filter { !$0.isEmpty }
            .joined(separator: ", ")
    }
}

/// A soccer event's line (G6): minute, glyph, player and caption, score.
private struct SoccerEventRow: View {
    let line: SoccerEventLine

    @ScaledMetric(relativeTo: .subheadline) private var minuteWidth: CGFloat = 40
    @ScaledMetric(relativeTo: .subheadline) private var glyphSize: CGFloat = 24

    var body: some View {
        HStack(alignment: .center, spacing: Theme.Grid.x1) {
            Text(line.minute)
                .font(Theme.Typography.rowEmphasized)
                .monospacedDigit()
                .foregroundStyle(Theme.Palette.metadata)
                .lineLimit(1)
                .frame(minWidth: minuteWidth, alignment: .leading)

            glyph
                .frame(width: glyphSize, height: glyphSize)

            VStack(alignment: .leading, spacing: Theme.Grid.textPair) {
                Text(line.title)
                    .font(Theme.Typography.headline)
                    .fixedSize(horizontal: false, vertical: true)
                if !line.caption.isEmpty {
                    Text(line.caption)
                        .font(Theme.Typography.metadata)
                        .foregroundStyle(Theme.Palette.metadata)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if let score = line.score {
                Text(score)
                    .font(Theme.Typography.rowFigure)
                    .lineLimit(1)
            }
        }
        // One element that says what the ball and the card's colour show.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(line.accessibilityText)
    }

    @ViewBuilder
    private var glyph: some View {
        switch line.glyph {
        case .goal:
            Image(systemName: "soccerball")
                .font(.body)
                .symbolRenderingMode(.hierarchical)
        case .yellowCard:
            card(.yellow)
        case .redCard:
            card(.red)
        }
    }

    /// A referee's card, drawn as a glyph: its corner is part of the
    /// drawing at this size, not a surface radius.
    private func card(_ color: Color) -> some View {
        RoundedRectangle(cornerRadius: 2)
            .fill(color)
            .frame(width: glyphSize * 0.5, height: glyphSize * 0.75)
    }
}

/// One injured player: name and position, status, and when they're due back.
private struct InjuryRow: View {
    let injury: InjuryEntry

    private var injuryText: String {
        [injury.side, injury.injury, injury.detail].filter { !$0.isEmpty }.joined(separator: " ")
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Grid.textPair) {
            HStack(alignment: .firstTextBaseline) {
                Text(injury.position.isEmpty ? injury.name : "\(injury.name), \(injury.position)")
                    .font(Theme.Typography.rowEmphasized)
                Spacer(minLength: Theme.Grid.x1)
                Text(injury.status)
                    .font(Theme.Typography.row)
                    .foregroundStyle(Theme.Palette.metadata)
            }
            let extra = [
                injuryText,
                injury.returnDate.isEmpty ? "" : "Return \(Self.returnDate(injury.returnDate))",
            ].filter { !$0.isEmpty }.joined(separator: " · ")
            if !extra.isEmpty {
                Text(extra)
                    .font(Theme.Typography.metadata)
                    .foregroundStyle(Theme.Palette.metadata)
            }
        }
        .padding(.vertical, Theme.Grid.x1)
        .frame(maxWidth: .infinity, minHeight: Theme.Layout.Row.single, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    /// `"2026-10-15"` in the sheet's one date style, "Thu, Oct 15" (with the
    /// year when it isn't this one), read as the calendar day it names;
    /// anything else as the feed wrote it.
    private static func returnDate(_ value: String) -> String {
        let utc = TimeZone(identifier: "UTC") ?? .gmt
        let parser = DateFormatter()
        parser.locale = Locale(identifier: "en_US_POSIX")
        parser.calendar = Calendar(identifier: .gregorian)
        parser.timeZone = utc
        parser.dateFormat = "yyyy-MM-dd"
        guard let date = parser.date(from: value) else { return value }
        var calendar = Calendar.autoupdatingCurrent
        calendar.timeZone = utc
        return GameCardContent.fullDate(of: date, now: .now, calendar: calendar)
    }
}

// MARK: - Win probability

/// Where the win-probability chart marks its periods (G4): a rule where
/// each period after the first begins, and each period's label ("Q1",
/// "H2", "OT", or an inning's number) centred over its stretch of the
/// line. Empty when the summary placed no point in a period. Pure, so the
/// tests drive it.
struct WinProbabilityMarks: Equatable {
    /// The x of each period's first point after the first period's.
    var boundaries: [Double] = []
    /// Each period's label, in order.
    var labels: [String] = []
    /// The x of the middle of each period's stretch, parallel to `labels`.
    var centers: [Double] = []

    init(starts: [GameStory.PeriodStart], pointCount: Int, style: LeagueDescriptor.PeriodStyle) {
        guard pointCount > 1, !starts.isEmpty else { return }
        let last = Double(pointCount - 1)
        boundaries = starts.dropFirst().map { Double($0.index) }
        for (offset, start) in starts.enumerated() {
            // The first period runs from the chart's left edge, over any
            // opening point that precedes its first play.
            let from = offset == 0 ? 0 : Double(start.index)
            let to = offset + 1 < starts.count ? Double(starts[offset + 1].index) : last
            labels.append(Self.label(period: start.period, style: style))
            centers.append((from + to) / 2)
        }
    }

    /// The label under period `period`: "Q1"–"Q4" for quarters, "H1" and
    /// "H2" for halves, "P1"–"P3" for hockey's periods, then "OT", "2OT" …;
    /// baseball's innings by number.
    static func label(period: Int, style: LeagueDescriptor.PeriodStyle) -> String {
        let regulation: Int?
        let prefix: String
        switch style {
        case .quarters:
            regulation = 4
            prefix = "Q"
        case .halves:
            regulation = 2
            prefix = "H"
        case .periods:
            regulation = 3
            prefix = "P"
        case .unnamed:
            regulation = nil
            prefix = ""
        }
        if let regulation, period > regulation {
            return overtimeLabel(period - regulation)
        }
        return "\(prefix)\(period)"
    }

    /// `labels[index]`, or empty past its end.
    func label(at index: Int) -> String {
        labels.indices.contains(index) ? labels[index] : ""
    }
}

/// The win probability's section: the followed team's chance of winning
/// over the game's plays, 0–100%, with an even-odds rule at 50%, drawn in
/// the team's accent with the periods marked beneath (G4). The feed gives
/// the home side's chance: an away team's is its complement.
struct WinProbabilitySection: View {
    let story: GameStory
    let league: LeagueDescriptor
    /// Whether the followed team is the home side: the chance drawn is the
    /// followed team's, whichever side it is.
    var followedIsHome = true
    /// The followed team's accent (`TeamColors.accent(for:)`, F3), for the
    /// line.
    var accent: Color = .accentColor

    @ScaledMetric(relativeTo: .caption) private var height: CGFloat = 128

    private var points: [WinProbabilityPoint] { story.winProbability }

    private var marks: WinProbabilityMarks {
        WinProbabilityMarks(
            starts: story.winProbabilityPeriodStarts,
            pointCount: story.winProbability.count,
            style: league.periodStyle
        )
    }

    /// Whose chance the line is: the followed team's abbreviation, or its
    /// side where the summary gave none.
    private var teamLabel: String {
        let abbreviation = followedIsHome ? story.homeAbbreviation : story.awayAbbreviation
        if abbreviation.isEmpty {
            return followedIsHome ? "Home" : "Away"
        }
        return abbreviation
    }

    /// The followed team's chance after `point`, from 0 to 1.
    private func chance(_ point: WinProbabilityPoint) -> Double {
        followedIsHome ? point.homeWinPercentage : 1 - point.homeWinPercentage
    }

    private var latest: Int {
        Int(((points.last.map(chance) ?? 0) * 100).rounded())
    }

    /// The x axis's right edge: the last point's index.
    private var lastX: Double { Double(max(points.count - 1, 1)) }

    var body: some View {
        GameSheetSectionView("Win Probability", identifier: "gameDetail.section.winProbability") {
            VStack(alignment: .leading, spacing: Theme.Layout.groupGap) {
                GroupHeader(teamLabel) {
                    Text("\(latest)%")
                        .font(Theme.Typography.figure)
                }

                chart
            }
            .padding(.horizontal, Theme.Layout.cardPadding)
            .padding(.top, Theme.Grid.x1)
            .padding(.bottom, Theme.Layout.cardPadding)
        }
    }

    private var chart: some View {
        Chart {
            RuleMark(y: .value("Even", 50.0))
                .foregroundStyle(Color.secondary.opacity(0.5))
                .lineStyle(StrokeStyle(lineWidth: 1, dash: [4, 4]))
            ForEach(points) { point in
                LineMark(
                    x: .value("Play", Double(point.index)),
                    y: .value("Win %", chance(point) * 100)
                )
                .interpolationMethod(.monotone)
                .foregroundStyle(accent)
                .lineStyle(StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
            }
        }
        .chartYScale(domain: 0...100)
        .chartXScale(domain: 0...lastX)
        .chartXAxis {
            // A rule where each period after the first begins…
            AxisMarks(values: marks.boundaries) { _ in
                AxisGridLine()
            }
            // …and each period's name under the middle of its stretch.
            AxisMarks(values: marks.centers) { value in
                AxisValueLabel {
                    Text(marks.label(at: value.index))
                        .font(Theme.Typography.label)
                        .foregroundStyle(Theme.Palette.metadata)
                }
            }
        }
        .chartYAxis {
            AxisMarks(values: [0.0, 50.0, 100.0]) { value in
                AxisGridLine()
                AxisValueLabel {
                    if let pct = value.as(Double.self) {
                        Text("\(Int(pct))%")
                            .font(Theme.Typography.label)
                            .foregroundStyle(Theme.Palette.metadata)
                    }
                }
            }
        }
        .frame(height: height)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(teamLabel) win probability")
        .accessibilityValue("\(latest)% after the latest play")
    }
}
