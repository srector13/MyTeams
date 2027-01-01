//
//  PlayerDetailView.swift
//  Hawk Nation
//
//  Created by Stephen Rector on 1/27/20.
//  Copyright © 2020 Stephen Rector. All rights reserved.
//

import SwiftUI
import Foundation

// MARK: - Sheet content

/// One cell in a player sheet's grid.
enum PlayerSheetCell: Sendable {
    /// A biography fact, drawn as a `FactTile` on the About card.
    case fact(title: String, info: String)
    /// A season statistic, drawn as a `StatRow` or one of the hero's chips.
    case stat(title: String, info: String)
    /// A rate drawn as a `StatRow` with a slim bar in the team's accent:
    /// `progress` runs 0–1, and a non-finite one (a rate over zero
    /// attempts) reads "N/A". With its `attempts`, where the feed gives
    /// them, a rate over fewer than `minimumBarAttempts` reads "0 of 3"
    /// with no bar (P3).
    case percentage(title: String, progress: Double, attempts: MadeAttempted? = nil)
}

/// One card of a player sheet: its cells, optionally under section titles.
///
/// Cells come grouped in rows, the order they read in. The sheet lifts the
/// Season Stats grid's key statistics into the hero's chips
/// (`featuredCells(for:)`) and lists the rest as labelled rows under each
/// section's title, which is written in sentence case.
struct PlayerSheetGrid: Sendable {
    struct Section: Sendable {
        var title: String?
        var rows: [[PlayerSheetCell]]
    }

    var sections: [Section]
    /// Shown beneath the sections, e.g. once a fetch found nothing.
    var message: String?
    /// The seasons the sheet's season picker offers, from the splits
    /// document the grid was read from.
    var seasons: AthleteSeasons = .empty
    /// Whether the fetch behind the grid failed, or answered without its
    /// season list: the sheet says it couldn't load the season, with a
    /// Retry, rather than that there is nothing in it (P8).
    var loadFailed = false

    init(sections: [Section], message: String? = nil) {
        self.sections = sections
        self.message = message
    }

    /// A single untitled section.
    init(rows: [[PlayerSheetCell]]) {
        self.init(sections: [Section(rows: rows)])
    }
}

/// A roster player the generic `PlayerDetailView` can describe: the facts on
/// its About card and the season statistics on its Season Stats card.
///
/// Each sport's player type conforms below; what the sheet shows is data, the
/// sheet itself is shared.
protocol PlayerSheetDescribing: RosterPlayer {
    /// The About card.
    var about: PlayerSheetGrid { get }

    /// The Season Stats card before `statistics(league:season:)` has
    /// answered.
    var placeholderStatistics: PlayerSheetGrid { get }

    /// Loads the player's statistics in `league` for `season`, an
    /// `AthleteSeason.value`, or for the feed's current season when `nil`.
    /// The grid's `seasons` are those the feed offers.
    func statistics(league: LeagueID, season: String?) async -> PlayerSheetGrid

    /// The statistics lifted out of the grid into the hero's key-stat
    /// chips, by their cell titles, in the order they're shown, chosen for
    /// the sport and the player's position. A title the grid lacks is
    /// skipped, so one list can serve two stat lines.
    var featuredStatistics: [PlayerSheetFeature] { get }
}

extension PlayerSheetDescribing {
    var featuredStatistics: [PlayerSheetFeature] { [] }
}

/// A headline statistic on a player sheet: the grid cell it's drawn from,
/// and the short label its chip shows ("PPG" for "Average Points").
struct PlayerSheetFeature: Sendable {
    var title: String
    var abbreviation: String
    /// Whether the chip takes a row of its own above the others, for a
    /// figure too wide to share one. It doesn't count toward the four
    /// chips.
    var spansRow: Bool
    /// The title of the section the cell is looked for in, for a title
    /// several sections share (football's "Yards"); `nil` looks in all.
    var section: String?
    /// What VoiceOver calls the chip ("Goals" for "Total Goals"); `nil`
    /// reads the cell's title.
    var spokenTitle: String?

    init(
        _ title: String,
        _ abbreviation: String,
        spansRow: Bool = false,
        in section: String? = nil,
        spoken spokenTitle: String? = nil
    ) {
        self.title = title
        self.abbreviation = abbreviation
        self.spansRow = spansRow
        self.section = section
        self.spokenTitle = spokenTitle
    }
}

extension PlayerSheetCell {
    /// The label the cell is drawn with, whatever its kind.
    var title: String {
        switch self {
        case .fact(let title, _), .stat(let title, _), .percentage(let title, _, _):
            return title
        }
    }

    /// Whether a feed value says nothing: empty, or one of the placeholders
    /// the feed and the parsers stand in for a missing value ("N/A", "--",
    /// "-"), whatever its case or padding.
    static func isMissing(_ value: String) -> Bool {
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty || ["n/a", "--", "-"].contains(trimmed.lowercased())
    }

    /// Whether the cell's figure is missing or zero however it's written
    /// ("0", "0.0", ".000/.000/.000", "0:00"), or its rate is zero or over
    /// no attempts. A fact is never empty in this sense.
    var isEmptyFigure: Bool {
        switch self {
        case .fact:
            return false
        case .stat(_, let info):
            return Self.isMissing(info)
                || info.trimmingCharacters(in: .whitespacesAndNewlines).allSatisfy { "0.,:/%-".contains($0) }
        case .percentage(_, let progress, _):
            return !progress.isFinite || progress == 0
        }
    }
}

extension PlayerSheetGrid {
    /// Whether the grid is a season with nothing in it yet: "0" games
    /// played, or every figure zero or missing, as a college line reads in
    /// October. The sheet says so in a line rather than drawing a grid of
    /// 0.0s. A grid with no cells at all isn't one: it has its own message.
    var hasNoFigures: Bool {
        let cells = sections.flatMap(\.rows).flatMap { $0 }
        guard !cells.isEmpty else { return false }
        let noGames = cells.contains { cell in
            guard case .stat(let title, _) = cell, title == "Games Played" else { return false }
            return cell.isEmptyFigure
        }
        return noGames || cells.allSatisfy(\.isEmptyFigure)
    }

    /// The About card's facts with something in them, trimmed: a fact the
    /// feed left empty or filled with "N/A" or "--" (a player opened from a
    /// box score has little else) is left out. Position is too: the sheet's
    /// header shows it.
    var aboutFacts: [(title: String, info: String)] {
        sections.flatMap(\.rows).flatMap { $0 }.compactMap { cell -> (title: String, info: String)? in
            guard case .fact(let title, let info) = cell, title != "Position",
                  !PlayerSheetCell.isMissing(info)
            else { return nil }
            return (title: title, info: info.trimmingCharacters(in: .whitespacesAndNewlines))
        }
    }

    /// The columns a stat grid lays `cells` out in, given the `fitting`
    /// that fit across it at their narrowest (P-4): one fewer where all of
    /// them would leave a lone cell on the last row and one fewer fills
    /// every row, as ten cells in threes left "Average Turnovers" alone.
    static func columnCount(fitting: Int, cells: Int) -> Int {
        let columns = max(fitting, 1)
        if columns > 2, cells % columns == 1, cells % (columns - 1) == 0 {
            return columns - 1
        }
        return columns
    }
}

extension BasketballPlayer: PlayerSheetDescribing {
    var about: PlayerSheetGrid {
        PlayerSheetGrid(rows: [
            [
                .fact(title: "Position", info: position),
                .fact(title: "Class", info: grade),
                .fact(title: "Status", info: status),
            ],
            [
                .fact(title: "Height", info: height),
                .fact(title: "Weight", info: weight),
                .fact(title: "Hometown", info: hometown),
            ],
        ])
    }

    var placeholderStatistics: PlayerSheetGrid { Self.grid(.empty) }

    func statistics(league: LeagueID, season: String?) async -> PlayerSheetGrid {
        let stats = await downloadBasketballPlayerStats(playerID: playerID, league: league, season: season)
        var sheet = Self.grid(stats)
        sheet.seasons = stats.seasons
        sheet.loadFailed = stats.loadFailed
        return sheet
    }

    /// Points, rebounds and assists a game, then minutes.
    var featuredStatistics: [PlayerSheetFeature] {
        [
            PlayerSheetFeature("Average Points", "PPG", spoken: "Points per game"),
            PlayerSheetFeature("Average Rebounds", "RPG", spoken: "Rebounds per game"),
            PlayerSheetFeature("Average Assists", "APG", spoken: "Assists per game"),
            PlayerSheetFeature("Average Minutes", "MPG", spoken: "Minutes per game"),
        ]
    }

    /// Scoring with its shooting rates, each over its season's attempts
    /// where the feed gives them (P3), rebounding, then the rest.
    static func grid(_ stats: BasketballPlayerStats) -> PlayerSheetGrid {
        func average(_ value: Float) -> String { String(format: "%.1f", value) }

        return PlayerSheetGrid(sections: [
            PlayerSheetGrid.Section(title: "Scoring", rows: [
                [
                    .stat(title: "Games Played", info: "\(stats.gamesPlayed)"),
                    .stat(title: "Average Minutes", info: average(stats.avgMinutes)),
                    .stat(title: "Average Points", info: average(stats.avgPoints)),
                ],
                [
                    .percentage(
                        title: "Field Goal Percentage",
                        progress: Double(stats.fieldGoalPct) / 100,
                        attempts: stats.fieldGoals
                    ),
                    .percentage(
                        title: "3-Point Percentage",
                        progress: Double(stats.threePointFieldGoalPct) / 100,
                        attempts: stats.threePointers
                    ),
                    .percentage(
                        title: "Free Throw Percentage",
                        progress: Double(stats.freeThrowPct) / 100,
                        attempts: stats.freeThrows
                    ),
                ],
            ]),
            PlayerSheetGrid.Section(title: "Rebounding", rows: [
                [
                    .stat(title: "Average Rebounds", info: average(stats.avgRebounds)),
                    .stat(title: "Avg. Defensive Rebounds", info: average(stats.avgDefensiveRebounds)),
                    .stat(title: "Avg. Offensive Rebounds", info: average(stats.avgOffensiveRebounds)),
                ],
            ]),
            PlayerSheetGrid.Section(title: "Playmaking & defense", rows: [
                [
                    .stat(title: "Average Assists", info: average(stats.avgAssists)),
                    .stat(title: "Average Blocks", info: average(stats.avgBlocks)),
                    .stat(title: "Average Steals", info: average(stats.avgSteals)),
                ],
                [
                    .stat(title: "Average Fouls", info: average(stats.avgFouls)),
                    .stat(title: "Average Turnovers", info: average(stats.avgTurnovers)),
                ],
            ]),
        ])
    }
}

extension FootBallPlayer: PlayerSheetDescribing {
    var about: PlayerSheetGrid {
        PlayerSheetGrid(rows: [
            [
                .fact(title: "Position", info: position),
                .fact(title: "Debut Year", info: debutYear),
                .fact(title: "College", info: college),
            ],
            [
                .fact(title: "Hometown", info: hometown),
                .fact(title: "Height", info: height),
                .fact(title: "Weight", info: weight),
            ],
            [
                .fact(title: "Age", info: age),
            ],
        ])
    }

    var placeholderStatistics: PlayerSheetGrid { Self.grid(.empty) }

    func statistics(league: LeagueID, season: String?) async -> PlayerSheetGrid {
        let stats = await downloadFootballPlayerStats(playerID: playerID, league: league, season: season)
        var sheet = Self.grid(stats)
        sheet.seasons = stats.seasons
        sheet.loadFailed = stats.loadFailed
        return sheet
    }

    /// By position group: a passer's, a runner's, a receiver's, a
    /// kicker's, a punter's or a defender's line (`footballKeyStats`).
    var featuredStatistics: [PlayerSheetFeature] {
        footballKeyStats(position: position)
    }

    /// One titled section per position-appropriate stat group.
    private static func grid(_ stats: FootballPlayerStats) -> PlayerSheetGrid {
        PlayerSheetGrid(
            sections: stats.groups.map { group in
                PlayerSheetGrid.Section(
                    title: group.title,
                    rows: group.rows.map { row in
                        row.map { PlayerSheetCell.stat(title: $0.label, info: $0.display) }
                    }
                )
            },
            message: stats.loaded && stats.groups.isEmpty && !stats.loadFailed
                ? "No season statistics are available for this player yet."
                : nil
        )
    }
}

extension BaseballPlayer: PlayerSheetDescribing {
    var about: PlayerSheetGrid {
        PlayerSheetGrid(rows: [
            [
                .fact(title: "Position", info: position),
                .fact(title: "Hometown", info: hometown),
                .fact(title: "College", info: college),
            ],
            [
                .fact(title: "Age", info: age),
                .fact(title: "Debut Year", info: debutYear),
                .fact(title: "Height", info: height),
            ],
            [
                .fact(title: "Weight", info: weight),
                .fact(title: "Batting Hand", info: batHand),
                .fact(title: "Throwing Hand", info: throwHand),
            ],
        ])
    }

    var placeholderStatistics: PlayerSheetGrid { grid(.empty) }

    func statistics(league: LeagueID, season: String?) async -> PlayerSheetGrid {
        let stats = await downloadBaseballPlayerStats(
            playerID: playerID,
            playerPosition: position,
            league: league,
            season: season
        )
        var sheet = grid(stats)
        sheet.seasons = stats.seasons
        sheet.loadFailed = stats.loadFailed
        return sheet
    }

    /// A starter's ERA, win-loss record, strikeouts and WHIP, a
    /// reliever's ERA, innings, strikeouts and WHIP
    /// (`baseballPitcherKeyStats`); a batter's average, home runs, RBIs and
    /// OPS.
    var featuredStatistics: [PlayerSheetFeature] {
        if position.contains("Pitcher") {
            return baseballPitcherKeyStats(position: position)
        }
        return [
            PlayerSheetFeature("Batting Average", "AVG", spoken: "Batting average"),
            PlayerSheetFeature("Home Runs", "HR", spoken: "Home runs"),
            PlayerSheetFeature("RBIs", "RBI", spoken: "Runs batted in"),
            PlayerSheetFeature("OPS", "OPS", spoken: "On-base plus slugging"),
        ]
    }

    /// Pitchers get the pitching line, titled from one table
    /// (`PlayerStatWording.pitching`); everyone else the batting line. A
    /// reliever's line has no win-loss record: his wins and losses have
    /// rows of their own, mostly zeros behind "Show all stats" (P9).
    func grid(_ stats: BaseballPlayerStats) -> PlayerSheetGrid {
        if position.contains("Pitcher") {
            func pitching(_ name: String, _ info: String) -> PlayerSheetCell {
                PlayerStatWording.pitching(name).stat(info)
            }
            var record: [PlayerSheetCell] = [
                pitching("ERA", String(format: "%.2f", stats.EarnedRunAverage)),
            ]
            if !isReliefPitcher(position) {
                record.append(pitching("winLoss", "\(stats.wins)-\(stats.losses)"))
            }
            record.append(pitching("WHIP", baseballWHIP(walks: stats.walks, hits: stats.hits, innings: stats.innings)))
            record.append(pitching("innings", "\(stats.innings)"))

            return PlayerSheetGrid(sections: [
                PlayerSheetGrid.Section(title: "Pitching", rows: [
                    record,
                    [
                        pitching("gamesPlayed", "\(stats.gamesPlayed)"),
                        pitching("gamesStarted", "\(stats.gamesStarted)"),
                        pitching("completeGames", "\(stats.completeGames)"),
                    ],
                    [
                        pitching("wins", "\(stats.wins)"),
                        pitching("losses", "\(stats.losses)"),
                        pitching("saves", "\(stats.saves)"),
                        pitching("saveOpportunities", "\(stats.saveOpportunities)"),
                    ],
                ]),
                PlayerSheetGrid.Section(title: "Against", rows: [
                    [
                        pitching("strikeouts", "\(stats.strikeouts)"),
                        pitching("walks", "\(stats.walks)"),
                        pitching("hits", "\(stats.hits)"),
                        pitching("homeRuns", "\(stats.homeRuns)"),
                    ],
                    [
                        pitching("runs", "\(stats.runs)"),
                        pitching("earnedRuns", "\(stats.earnedRuns)"),
                        pitching("opponentAvg", baseballRate(stats.opponentAvg)),
                    ],
                ]),
            ])
        }

        return PlayerSheetGrid(sections: [
            PlayerSheetGrid.Section(title: "Hitting", rows: [
                [
                    .stat(title: "Batting Average", info: baseballRate(stats.Avg)),
                    .stat(title: "Home Runs", info: "\(stats.HomeRuns)"),
                    .stat(title: "RBIs", info: String(format: "%.0f", stats.RBIs)),
                    .stat(title: "OPS", info: baseballRate(stats.OPS)),
                ],
                [
                    .stat(title: "At Bats", info: "\(stats.AtBats)"),
                    .stat(title: "Runs", info: "\(stats.Runs)"),
                    .stat(title: "Hits", info: "\(stats.Hits)"),
                    .stat(title: "Doubles", info: "\(stats.Doubles)"),
                    .stat(title: "Triples", info: "\(stats.Triples)"),
                ],
                [
                    .stat(title: Self.slashLineTitle, info: baseballSlashLine(stats)),
                ],
            ]),
            PlayerSheetGrid.Section(title: "Plate discipline", rows: [
                [
                    .stat(title: "Walks", info: "\(stats.Walks)"),
                    .stat(title: "Strikeouts", info: "\(stats.Strikeouts)"),
                    .stat(title: "Hit By Pitches", info: "\(stats.HitByPitch)"),
                ],
            ]),
            PlayerSheetGrid.Section(title: "Base running", rows: [
                [
                    .stat(title: "Stolen Bases", info: "\(stats.StolenBases)"),
                    .stat(title: "Caught Stealing", info: "\(stats.CaughtStealing)"),
                ],
            ]),
        ])
    }

    /// The slash line's cell title, which VoiceOver reads for its row.
    private static let slashLineTitle = "Batting Average / On-Base / Slugging"
}

/// A batter's AVG/OBP/SLG as a box score prints it, `".281/.357/.455"`: a
/// rate under one loses its leading zero, a rate of one or more
/// (`"1.000"`) keeps it.
func baseballSlashLine(_ stats: BaseballPlayerStats) -> String {
    [stats.Avg, stats.OnBasePct, stats.SlugAvg]
        .map(baseballRate)
        .joined(separator: "/")
}

extension SoccerPlayer: PlayerSheetDescribing {
    var about: PlayerSheetGrid {
        PlayerSheetGrid(rows: [
            [
                .fact(title: "Position", info: position),
                .fact(title: "Age", info: age),
                .fact(title: "Birth Country", info: birthPlace),
            ],
            [
                .fact(title: "Citizenship", info: citizenshipCountry),
                .fact(title: "Height", info: height),
                .fact(title: "Weight", info: weight),
            ],
        ])
    }

    /// The season totals usually arrive with the roster, so there is nothing
    /// to wait for.
    var placeholderStatistics: PlayerSheetGrid {
        hasSeasonStats ? seasonTotals : PlayerSheetGrid(sections: [])
    }

    /// A player the roster listed without totals gets the athlete
    /// document's headline figures instead. Neither has seasons to pick
    /// from, so `season` goes unused.
    func statistics(league: LeagueID, season: String?) async -> PlayerSheetGrid {
        guard !hasSeasonStats else { return seasonTotals }
        let stats = await downloadSoccerPlayerStats(playerID: playerID, playerPosition: position, league: league)
        return Self.headline(stats, keeper: isSoccerGoalkeeper(position))
    }

    /// The player's line on the pitch (`SoccerRole`), which picks the
    /// tiles and the order of the groups (P1).
    var soccerRole: SoccerRole { SoccerRole(position: position) }

    /// The tiles for the player's line (`soccerKeyStats(role:)`). One list
    /// serves both the roster's season totals and the athlete document's
    /// headline figures, skipping what a line lacks (the roster has no
    /// clean sheets; no soccer feed has minutes, tackles or interceptions).
    var featuredStatistics: [PlayerSheetFeature] {
        soccerKeyStats(role: soccerRole)
    }

    /// The roster's `appearances` counts substitute appearances too, so
    /// starts are the difference. (They used to be shown as `appearances`,
    /// and games played as `appearances + subAppearances`, counting every
    /// substitute appearance twice.)
    private var starts: Int { max(appearances - subAppearances, 0) }

    /// Keepers get the goalkeeping line; everyone else the outfield line:
    /// appearances, attacking (with shot accuracy and conversion as rates
    /// over the shots, and rates a game: no soccer feed carries minutes, so
    /// per 90 can't be worked out) and discipline, in the order the
    /// player's line reads them (P1): a defender's discipline before his
    /// attacking, a forward's attacking first. A defender's appearances
    /// add the goals let in while he was on the pitch, the roster's
    /// `goalsConceded` for an outfield player. Every row is titled from one
    /// table (`PlayerStatWording.soccer`), so a tile and its row agree (P7).
    private var seasonTotals: PlayerSheetGrid {
        func stat(_ name: String, _ value: Int) -> PlayerSheetCell {
            PlayerStatWording.soccer(name).stat("\(value)")
        }
        func rate(_ name: String, _ made: Int, of attempts: Int) -> PlayerSheetCell {
            .percentage(
                title: PlayerStatWording.soccer(name).title,
                progress: Double(made) / Double(attempts),
                attempts: MadeAttempted(made: made, attempted: attempts)
            )
        }
        func perGame(_ name: String, _ total: Int) -> PlayerSheetCell {
            PlayerStatWording.soccer(name).stat(perGameRate(total, games: appearances))
        }

        let discipline = PlayerSheetGrid.Section(title: "Discipline", rows: [
            [
                stat("foulsCommitted", fouls),
                stat("foulsSuffered", foulsSuffered),
            ],
            [
                stat("yellowCards", yellowCards),
                stat("redCards", redCards),
                stat("ownGoals", ownGoals),
            ],
        ])

        if soccerRole == .goalkeeper {
            return PlayerSheetGrid(sections: [
                PlayerSheetGrid.Section(title: "Appearances", rows: [
                    [
                        stat("appearances", appearances),
                        stat("starts", starts),
                    ],
                ]),
                PlayerSheetGrid.Section(title: "Goalkeeping", rows: [
                    [
                        stat("saves", saves),
                        stat("goalsConceded", goalsConceded),
                        stat("shotsFaced", shotsFaced),
                    ],
                    [
                        rate("savePct", saves, of: shotsFaced),
                        perGame("savesPerGame", saves),
                        perGame("concededPerGame", goalsConceded),
                    ],
                ]),
                discipline,
            ])
        }

        var appearing: [PlayerSheetCell] = [
            stat("appearances", appearances),
            stat("starts", starts),
            stat("subIns", subAppearances),
        ]
        if soccerRole == .defender {
            appearing.append(stat("goalsConcededOnPitch", goalsConceded))
        }
        let appearancesSection = PlayerSheetGrid.Section(title: "Appearances", rows: [appearing])
        let attacking = PlayerSheetGrid.Section(title: "Attacking", rows: [
            [
                stat("totalGoals", totalGoals),
                stat("goalAssists", goalAssists),
            ],
            [
                stat("totalShots", totalShots),
                stat("shotsOnTarget", shotsOnTarget),
                rate("shotAccuracy", shotsOnTarget, of: totalShots),
                rate("conversionRate", totalGoals, of: totalShots),
            ],
            [
                perGame("goalsPerGame", totalGoals),
                perGame("shotsPerGame", totalShots),
                stat("offsides", offsides),
            ],
        ])

        switch soccerRole {
        case .defender:
            return PlayerSheetGrid(sections: [appearancesSection, discipline, attacking])
        case .forward:
            return PlayerSheetGrid(sections: [attacking, appearancesSection, discipline])
        case .midfielder, .goalkeeper:
            return PlayerSheetGrid(sections: [appearancesSection, attacking, discipline])
        }
    }

    /// The athlete document's headline figures, titled as the roster's
    /// are. See `SoccerPlayerStats`. A document that didn't arrive is a
    /// failed load (P8), not a player with no statistics.
    private static func headline(_ stats: SoccerPlayerStats, keeper: Bool) -> PlayerSheetGrid {
        func stat(_ name: String, _ info: String) -> PlayerSheetCell {
            PlayerStatWording.soccer(name).stat(info)
        }
        guard !stats.loadFailed else {
            var failed = PlayerSheetGrid(sections: [])
            failed.loadFailed = true
            return failed
        }
        guard stats.hasFigures else {
            return PlayerSheetGrid(
                sections: [],
                message: "No season statistics are available for this player yet."
            )
        }
        if keeper {
            return PlayerSheetGrid(sections: [
                PlayerSheetGrid.Section(title: "Goalkeeping", rows: [[
                    stat("starts", stats.starts),
                    stat("saves", stats.saves),
                    stat("cleanSheet", stats.cleanSheets),
                    stat("goalsConceded", stats.goalsConceded),
                ]]),
            ])
        }
        return PlayerSheetGrid(sections: [
            PlayerSheetGrid.Section(title: "Appearances", rows: [[
                stat("starts", stats.starts),
                stat("subIns", stats.substituteAppearances),
            ]]),
            PlayerSheetGrid.Section(title: "Attacking", rows: [[
                stat("totalGoals", stats.goals),
                stat("goalAssists", stats.assists),
                stat("totalShots", stats.shots),
            ]]),
        ])
    }
}

extension HockeyPlayer: PlayerSheetDescribing {
    var about: PlayerSheetGrid {
        PlayerSheetGrid(rows: [
            [
                .fact(title: "Position", info: position),
                .fact(title: "Age", info: age),
                .fact(title: "Shoots", info: shoots),
            ],
            [
                .fact(title: "Height", info: height),
                .fact(title: "Weight", info: weight),
                .fact(title: "Hometown", info: hometown),
            ],
        ])
    }

    var placeholderStatistics: PlayerSheetGrid { Self.grid(.empty) }

    func statistics(league: LeagueID, season: String?) async -> PlayerSheetGrid {
        let line = await downloadHockeyPlayerStats(playerID: playerID, league: league, season: season)
        var sheet = Self.grid(line)
        sheet.seasons = line.seasons
        sheet.loadFailed = line.loadFailed
        return sheet
    }

    /// The feed's own labels (`displayNames`): a goalie's line first, as a
    /// skater's has none of its stats, then a skater's goals, assists,
    /// points and plus/minus. A goalie's line also has "Time On Ice Per
    /// Game", but the sheet shows four at most.
    var featuredStatistics: [PlayerSheetFeature] {
        [
            PlayerSheetFeature("Goals Against Average", "GAA", spoken: "Goals against average"),
            PlayerSheetFeature("Save Percentage", "SV%", spoken: "Save percentage"),
            PlayerSheetFeature("Wins", "W", spoken: "Wins"),
            PlayerSheetFeature("Shutouts", "SO", spoken: "Shutouts"),
            PlayerSheetFeature("Goals", "G", spoken: "Goals"),
            PlayerSheetFeature("Assists", "A", spoken: "Assists"),
            PlayerSheetFeature("Points", "PTS", spoken: "Points"),
            PlayerSheetFeature("Plus/Minus Rating", "+/-", spoken: "Plus-minus"),
        ]
    }

    /// The season line under "Skating" or "Goaltending", three stats a
    /// row, each labelled with the feed's own name for it. A skater and a
    /// goalie get different stats; see `hockeySheetStats(from:)`.
    private static func grid(_ line: SplitsSeasonLine) -> PlayerSheetGrid {
        let stats = hockeySheetStats(from: line)
        let title = line.stat("savePct") != nil ? "Goaltending" : "Skating"
        let rows = stride(from: 0, to: stats.count, by: 3).map { start in
            stats[start ..< min(start + 3, stats.count)].map {
                PlayerSheetCell.stat(title: $0.label, info: $0.display)
            }
        }
        return PlayerSheetGrid(
            sections: stats.isEmpty ? [] : [PlayerSheetGrid.Section(title: title, rows: rows)],
            message: line.loaded && stats.isEmpty && !line.loadFailed
                ? "No season statistics are available for this player yet."
                : nil
        )
    }
}


// MARK: - Sheet

/// The sheet a roster card opens: the player over the team's light, this
/// season's key numbers as chips across the hero's foot, then their season
/// statistics, recent games and biography as sections on the page, which
/// rises over the hero as the team page's does (T-4). On an iPad the
/// sections keep to a 640 pt column, the stat groups two across (P11).
///
/// The hero fades as it scrolls under the sheet's top edge, the picture
/// first so the grabber never sits over it, and a compact bar with the
/// player's name fades in there in its place. A short page is padded so
/// the hero always finishes collapsing into that bar (P10).
struct PlayerDetailView<Player: PlayerSheetDescribing>: View {
    /// An About tile's narrowest width: two across at the default text
    /// size, one at the largest.
    @ScaledMetric(relativeTo: .body) private var factMinimumWidth: CGFloat = 144
    /// A circled photo, growing with the name under it, to a point.
    @ScaledMetric(relativeTo: .largeTitle) private var photoSize: CGFloat = Theme.Layout.Headshot.hero
    /// The monogram's circle, likewise.
    @ScaledMetric(relativeTo: .largeTitle) private var monogramSize: CGFloat = Theme.Layout.Crest.xxl

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.displayScale) private var displayScale
    @Environment(\.dismiss) private var dismiss

    private var settings = AdaptiveSettings()

    let player: Player
    let team: TeamRef

    @State private var statistics: PlayerSheetGrid
    /// Whether `statistics(league:season:)` has answered for `season`.
    @State private var loaded = false
    /// Bumped by Retry, to fetch the season again after a failed load (P8).
    @State private var statisticsAttempt = 0
    /// Bumped by the game-log card's Retry.
    @State private var gameLogAttempt = 0
    /// Whether "Show all stats" has opened the zero rows and groups (P2).
    @State private var showsAllStats = false
    /// The seasons the picker offers, from the first fetch: a past season's
    /// document lists only itself.
    @State private var seasons: [AthleteSeason] = []
    /// The picker's selection, an `AthleteSeason.value`; empty until the
    /// first fetch says which season it is for.
    @State private var season = ""
    /// The season `statistics` is for.
    @State private var statisticsSeason = ""
    /// The season the first fetch was for: the feed's current one.
    @State private var currentSeason = ""
    /// The earlier season the sheet opened on because the current one has
    /// nothing in it yet (`playerSheetOpeningFallback`); empty when it
    /// opened on the current one.
    @State private var fallbackSeason = ""
    @State private var gameLog = AthleteGameLog.empty
    /// The `gameLogRequest` `gameLog` answers, once it has.
    @State private var gameLogAnswers: String?
    /// Whether the game-log card has scrolled into view. Its request waits
    /// for that, so a sheet opened and closed costs no extra fetch.
    @State private var gameLogVisible = false
    @State private var scrollOffset: CGFloat = 0
    @State private var headerHeight: CGFloat = 0
    /// The scroll view's height, which the page grows to fill so a short
    /// sheet can still scroll the header away (P10).
    @State private var viewportHeight: CGFloat = 0
    /// Where the hero's picture comes from, which decides how it is framed
    /// (`PlayerHeroPortrait`).
    @State private var headshotSource: AthleteHeadshotSource

    init(player: Player, team: TeamRef) {
        self.player = player
        self.team = team
        _statistics = State(initialValue: player.placeholderStatistics)
        _headshotSource = State(initialValue: AthleteHeadshotSource.initial(photo: player.photo))
    }

    /// Every colour of the hero, for the backdrop, the text and chips on
    /// it, the compact bar and the close button. `fillHex(for:)` stands in
    /// a fallback for a team the feed gave no colour (B-1).
    private var sheetPalette: Theme.HeroPalette {
        Theme.HeroPalette(
            fillHex: TeamColors.fillHex(for: team),
            scheme: colorScheme,
            intensity: settings.ambientIntensity
        )
    }

    /// The team's colour as a mark on the cards (F3): the rate bars, a
    /// scoring chip's wash. Lightened where the team colour would vanish
    /// on a dark card, as navy does.
    private var accentColor: Color { TeamColors.accent(for: team) }

    var body: some View {
        let palette: Theme.HeroPalette = sheetPalette
        ScrollView(.vertical) {
            VStack(spacing: 0) {
                header(palette)
                    .onGeometryChange(for: CGFloat.self) { proxy in
                        proxy.size.height
                    } action: { height in
                        headerHeight = height
                    }

                page
            }
        }
        .scrollIndicators(.hidden)
        // The compact bar is opaque team colour: nothing to soften there.
        .scrollEdgeEffectHidden(true, for: .top)
        .onScrollGeometryChange(for: CGFloat.self) { geometry in
            geometry.contentOffset.y + geometry.contentInsets.top
        } action: { _, offset in
            scrollOffset = max(offset, 0)
        }
        .onScrollGeometryChange(for: CGFloat.self) { geometry in
            geometry.containerSize.height
        } action: { _, height in
            viewportHeight = height
        }
        // The hero's light, behind the scroll view rather than beside it
        // in a stack: a background never adds to the sheet's layout, so
        // nothing drawn in it can make the sheet wider than the screen.
        .background(alignment: .top) {
            heroBackdrop(palette)
        }
        // The grouped page, showing past the foot of a short page.
        .background(Theme.Surface.content)
        .overlay(alignment: .top) {
            compactBar(palette)
        }
        .overlay(alignment: .topTrailing) {
            closeButton(palette)
        }
        // Full height: the header alone fills most of a medium detent.
        .presentationDetents([.large])
        // A page-sized sheet on iPad, not the small form sheet.
        .presentationSizing(.page)
        .presentationDragIndicator(.visible)
        .task(id: "\(season)#\(statisticsAttempt)") {
            await loadStatistics()
        }
    }

    /// Loads the statistics for the picked season, or for the feed's current
    /// one before anything is picked. Adopting that first fetch's season
    /// into the picker re-runs this, which then has nothing to do; a Retry
    /// after a failed load fetches again.
    ///
    /// A first fetch that finds the current season with nothing in it yet
    /// goes on to the season before, and opens on that when it has figures
    /// (`playerSheetOpeningFallback`); the picker still offers both.
    private func loadStatistics() async {
        guard !loaded || season != statisticsSeason || statistics.loadFailed else { return }
        let requested = season.isEmpty ? nil : season
        loaded = false
        var loadedStatistics = await player.statistics(league: team.league, season: requested)
        // A newer pick has taken over.
        guard !Task.isCancelled else { return }
        let offered: [AthleteSeason] = seasons.isEmpty ? loadedStatistics.seasons.options : seasons
        let firstSeason: String = requested ?? loadedStatistics.seasons.selected ?? ""
        var shownSeason: String = firstSeason
        var openedOnEarlier = false
        if requested == nil,
           let earlier = playerSheetOpeningFallback(
               current: firstSeason,
               seasons: offered,
               state: loadedStatistics.seasonState
           ) {
            let earlierStatistics = await player.statistics(league: team.league, season: earlier.value)
            guard !Task.isCancelled else { return }
            if earlierStatistics.seasonState == .figures, !earlierStatistics.sections.isEmpty {
                loadedStatistics = earlierStatistics
                shownSeason = earlier.value
                openedOnEarlier = true
            }
        }
        // Everything at once, so the season menu never shows half an answer.
        statistics = loadedStatistics
        seasons = offered
        statisticsSeason = shownSeason
        if requested == nil {
            currentSeason = firstSeason
            fallbackSeason = openedOnEarlier ? shownSeason : ""
        }
        loaded = true
        if season.isEmpty {
            season = statisticsSeason
        }
    }

    // MARK: Hero

    /// The close button's inset from the sheet's top and trailing edges.
    private static var closeInset: CGFloat { Theme.Grid.x2 }

    /// The band at the top of the sheet the compact bar fills, under the
    /// system grabber and the close button: the button's inset, its 44 pt,
    /// and a little below.
    private static var barHeight: CGFloat {
        closeInset + Theme.Layout.minimumHitTarget + Theme.Grid.x1
    }

    /// Where the hero's picture starts: below the close button's foot
    /// (its inset and its 44 pt), so nothing in the hero runs under the
    /// button at any width or text size.
    private static var heroTopInset: CGFloat { Theme.Grid.x8 }

    /// How far the hero's colour runs below the header, so pulling the page
    /// down shows colour rather than the grouped page.
    private static var heroOverscroll: CGFloat { 240 }

    /// The tallest ESPN's cut-out is drawn, the widest a circled photo and
    /// the monogram grow with the text, and the sizes of the decoration
    /// behind them.
    private static var cutoutLimit: CGFloat { 220 }
    private static var photoLimit: CGFloat { 192 }
    private static var monogramLimit: CGFloat { 144 }
    private static var monogramFontSize: CGFloat { 34 }
    private static var crestGlowSize: CGFloat { 300 }
    private static var crestGlowBlur: CGFloat { 40 }
    private static var watermarkSize: CGFloat { 240 }

    /// 0 with the header in full view, 1 once it has scrolled under the
    /// compact bar.
    private var collapseProgress: CGFloat {
        Theme.heroCollapseProgress(offset: scrollOffset, heroHeight: headerHeight, barHeight: Self.barHeight)
    }

    /// The compact bar comes in over the last quarter of the collapse, or
    /// all at once near its end under Reduce Motion.
    private var compactBarOpacity: Double {
        Double(Theme.heroCompactOpacity(progress: collapseProgress, reduceMotion: settings.reduceMotion))
    }

    /// The picture is gone before its top edge reaches the grabber: it
    /// fades over the first scroll it takes to get there, ahead of the rest
    /// of the header (P10).
    private var portraitOpacity: Double {
        let distance = max(Self.heroTopInset - Theme.Grid.x1, 1)
        return Double(1 - min(max(scrollOffset / distance, 0), 1))
    }

    /// The page's least height: enough, under the header, for the scroll
    /// to carry the header all the way under the compact bar however
    /// little the page holds (P10), and to cover the hero's overscroll.
    private var pageMinimumHeight: CGFloat {
        max(Self.heroOverscroll + Self.barHeight, viewportHeight - Self.barHeight)
    }

    /// The page's column: 640 pt on an iPad's regular width (P11), the
    /// readable width otherwise (a no-op on an iPhone).
    private var columnWidth: CGFloat {
        horizontalSizeClass == .regular ? 640 : Theme.readableWidth
    }

    /// Whether the stat groups sit two across: on an iPad's regular width,
    /// below the accessibility text sizes (P11).
    private var groupsInTwoColumns: Bool {
        horizontalSizeClass == .regular && !dynamicTypeSize.isAccessibilitySize
    }

    /// How the hero frames the player's picture.
    private var portrait: PlayerHeroPortrait { PlayerHeroPortrait(source: headshotSource) }

    /// The picture's height: the cut-out's, or the side of the circle a
    /// photo or the monogram sits in. At accessibility sizes each keeps to
    /// its base size, so the hero leaves room for the page.
    private var portraitHeight: CGFloat {
        let large = dynamicTypeSize.isAccessibilitySize
        switch portrait {
        case .cutout:
            return playerCutoutHeight(
                pixelHeight: espnHeadshotPixelSize.height,
                displayScale: displayScale,
                limit: large ? Theme.Layout.Headshot.hero : Self.cutoutLimit
            )
        case .circle:
            return large ? Theme.Layout.Headshot.hero : min(photoSize, Self.photoLimit)
        case .monogram:
            return large ? Theme.Layout.Crest.xxl : min(monogramSize, Self.monogramLimit)
        }
    }

    /// The team's light behind the header. It never scrolls: the page
    /// covers it. In dark mode it ends at the header's foot, where it has
    /// faded into the page's own colour; in light it runs on under the
    /// page's rounded corners. The colour beneath it shows only when the
    /// page is pulled down. It reaches into any landscape side insets (B5).
    /// Exactly as wide as the sheet: its decoration is clipped to it.
    private func heroBackdrop(_ palette: Theme.HeroPalette) -> some View {
        let height: CGFloat = headerHeight + (palette.isDark ? 0 : Theme.Radius.page)
        return ZStack(alignment: .top) {
            Rectangle()
                .fill(palette.isDark ? palette.pageTop : palette.foot)
                .frame(height: headerHeight + Self.heroOverscroll)

            HeroBackdrop(palette: palette) {
                heroDecoration(palette)
            }
            .frame(height: height)
            .clipped()
        }
        .ignoresSafeArea(.container, edges: .horizontal)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// The light and the number behind the hero's picture. The backdrop
    /// drops both where the hero is flat (Reduce Transparency, Increase
    /// Contrast); the number also goes at accessibility text sizes.
    ///
    /// Both are wider than a phone (the glow's layer is 460 pt across), so
    /// they are drawn as an overlay on a clear fill of the backdrop's own
    /// size: an overlay's content never adds to its view's size, where a
    /// flexible frame grows to fit a child wider than it was offered.
    private func heroDecoration(_ palette: Theme.HeroPalette) -> some View {
        Color.clear
            .overlay(alignment: .top) {
                ZStack(alignment: .top) {
                    crestGlow(palette)

                    if !number.isEmpty && !dynamicTypeSize.isAccessibilitySize {
                        jerseyWatermark(palette)
                    }
                }
            }
    }

    /// The team's crest, blurred, glowing behind the picture
    /// (`PlayerCrestGlow`). The sheet's one blur, on a layer that never
    /// scrolls. It is faded out by the picture's lower edge, so the name
    /// beneath always sits on the plain team colour.
    private func crestGlow(_ palette: Theme.HeroPalette) -> some View {
        let glow = PlayerCrestGlow(fillHex: palette.fillHex, inkHex: palette.inkHex, dark: palette.isDark)
        let blend: BlendMode
        switch glow.blend {
        case .softLight:
            blend = .softLight
        case .plusLighter:
            blend = .plusLighter
        case .multiply:
            blend = .multiply
        }
        // Room around the crest for its blur, so the layer's edge never
        // shows.
        let margin: CGFloat = Self.crestGlowBlur * 2
        let side: CGFloat = Self.crestGlowSize + margin * 2
        let pictureHeight: CGFloat = portraitHeight
        let foot: CGFloat = min((side + pictureHeight) / (side * 2), 1)
        let fade: [Gradient.Stop] = [
            Gradient.Stop(color: Color.black, location: 0),
            Gradient.Stop(color: Color.black, location: max(foot - 0.1, 0)),
            Gradient.Stop(color: Color.clear, location: foot),
        ]
        return TeamLogo(team: team, size: Self.crestGlowSize, forceVariant: .default)
            .withoutTeamLinks()
            .padding(margin)
            .blur(radius: Self.crestGlowBlur)
            .mask {
                LinearGradient(stops: fade, startPoint: .top, endPoint: .bottom)
            }
            .opacity(glow.opacity)
            // Flattened first, so the blend takes the blurred crest whole.
            .drawingGroup()
            .blendMode(blend)
            // Centred on the picture.
            .offset(y: Self.heroTopInset + pictureHeight / 2 - side / 2)
    }

    /// The jersey number, very large and very faint, from the centre line
    /// off the trailing edge (`playerWatermarkOpacity`).
    private func jerseyWatermark(_ palette: Theme.HeroPalette) -> some View {
        let opacity = playerWatermarkOpacity(
            fillHex: palette.fillHex,
            footHex: palette.footHex,
            inkHex: palette.inkHex
        )
        return Text(number)
            .font(.system(size: Self.watermarkSize, weight: .heavy))
            .foregroundStyle(palette.ink.opacity(opacity))
            .lineLimit(1)
            .fixedSize()
            .frame(width: 0, alignment: .leading)
            .offset(x: Theme.Grid.x3)
            .padding(.top, Theme.Grid.x2)
    }

    private func header(_ palette: Theme.HeroPalette) -> some View {
        VStack(spacing: Theme.Grid.x2) {
            identity(palette)

            heroStats(palette)
        }
        // The page's column, on an iPad.
        .readableContentWidth(columnWidth)
        .padding(.horizontal, Theme.Layout.screenMargin(horizontalSizeClass))
        .padding(.top, Self.heroTopInset)
        .padding(.bottom, Theme.Grid.x3)
        .frame(maxWidth: .infinity)
        .heroPalette(palette)
        .opacity(Double(1 - collapseProgress))
        .motionAnimation(Theme.Motion.stateChange, value: portrait)
        .motionAnimation(Theme.Motion.stateChange, value: loaded)
    }

    /// The picture over the name, number and position: one header to
    /// VoiceOver.
    private func identity(_ palette: Theme.HeroPalette) -> some View {
        VStack(spacing: Theme.Grid.x2) {
            heroPortrait(palette)
                .opacity(portraitOpacity)

            VStack(spacing: Theme.Grid.x1) {
                Text(player.name)
                    .screenTitleFont()
                    .multilineTextAlignment(.center)

                subtitle(palette)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(Text(headerAccessibilityLabel))
        .accessibilityAddTraits(.isHeader)
    }

    /// "Name, number 23, Guard", leaving out what the feed left out.
    private var headerAccessibilityLabel: String {
        var parts = [player.name]
        if !number.isEmpty { parts.append("number \(number)") }
        if !position.isEmpty { parts.append(position) }
        return parts.joined(separator: ", ")
    }

    private var number: String { player.number.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var position: String { player.position.trimmingCharacters(in: .whitespacesAndNewlines) }

    /// The number in an outlined capsule beside the position, or above it
    /// at accessibility sizes, in the hero's ink. An outline rather than a
    /// fill, so the ink keeps its full contrast on the team colour.
    @ViewBuilder
    private func subtitle(_ palette: Theme.HeroPalette) -> some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: Theme.Grid.half))
            : AnyLayout(HStackLayout(spacing: Theme.Grid.x1))
        layout {
            if !number.isEmpty {
                Text("#\(number)")
                    .font(Theme.Typography.rowEmphasized.monospacedDigit())
                    .padding(.horizontal, Theme.Grid.x1)
                    .padding(.vertical, Theme.Grid.half)
                    .overlay {
                        Capsule()
                            .strokeBorder(palette.ink.opacity(0.6), lineWidth: 1)
                    }
            }
            if !position.isEmpty {
                Text(position)
                    .font(Theme.Typography.headline)
                    .multilineTextAlignment(.center)
            }
        }
    }

    /// The player's picture, framed by where it came from (`AthleteHeadshot`
    /// tries ESPN, then for soccer FotMob, API-Football, TheSportsDB, then
    /// Wikimedia Commons): ESPN's cut-out uncircled, standing on its lower
    /// edge; another source's photo in a circle; with none, the number as
    /// a monogram, never a silhouette. One headshot view throughout, so a
    /// change of source reframes the picture without loading it again.
    /// Long-press a fallback photo for its credit.
    private func heroPortrait(_ palette: Theme.HeroPalette) -> some View {
        let style: PlayerHeroPortrait = portrait
        let height: CGFloat = portraitHeight
        return ZStack {
            framedHeadshot(palette, style: style, height: height)
                .opacity(style == .monogram ? 0 : 1)

            if style == .monogram {
                monogram(palette, side: height)
            }
        }
        .accessibilityHidden(true)
    }

    /// The headshot in `style`'s frame: the cut-out at its own shape,
    /// `height` tall, anything else filling a circle `height` across.
    private func framedHeadshot(
        _ palette: Theme.HeroPalette,
        style: PlayerHeroPortrait,
        height: CGFloat
    ) -> some View {
        let isCutout: Bool = style == .cutout
        let width: CGFloat? = isCutout ? nil : height
        let mode: ContentMode = isCutout ? .fit : .fill
        let ground: Color = palette.ink.opacity(isCutout ? 0 : 0.15)
        let shape: AnyShape = isCutout ? AnyShape(Rectangle()) : AnyShape(Circle())
        // The cut-out's flat lower edge dissolves into the team colour.
        let fade: [Gradient.Stop] = [
            Gradient.Stop(color: Color.black, location: 0),
            Gradient.Stop(color: Color.black, location: isCutout ? 0.84 : 1),
            Gradient.Stop(color: isCutout ? Color.clear : Color.black, location: 1),
        ]
        return AthleteHeadshot(player, league: team.league, team: team, showsProgress: false) {
            Color.clear
        }
        .onResolve { source in
            headshotSource = source
        }
        .aspectRatio(contentMode: mode)
        .frame(width: width, height: height, alignment: .bottom)
        .background(ground, in: Circle())
        .clipShape(shape)
        .overlay {
            if style == .circle {
                Circle()
                    .strokeBorder(palette.ink.opacity(0.35), lineWidth: 2)
            }
        }
        .mask {
            LinearGradient(stops: fade, startPoint: .top, endPoint: .bottom)
        }
    }

    /// The number, or the player's initials (`playerMonogram`), in a
    /// circle of the hero's chip colour, which its ink always reads on.
    private func monogram(_ palette: Theme.HeroPalette, side: CGFloat) -> some View {
        Text(playerMonogram(number: number, name: player.name))
            .displayFont(Self.monogramFontSize)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
            .foregroundStyle(palette.chipInk)
            .padding(Theme.Grid.x1)
            .frame(width: side, height: side)
            .background(palette.chipTint, in: Circle())
            .overlay {
                Circle()
                    .strokeBorder(palette.chipInk.opacity(0.35), lineWidth: 2)
            }
    }

    /// The headshot again, small, at the head of the compact bar.
    private func compactHeadshot(_ palette: Theme.HeroPalette) -> some View {
        AthleteHeadshot(player, league: team.league, team: team, showsProgress: false) {
            Color.clear
        }
        .aspectRatio(contentMode: .fill)
        .frame(width: Theme.Layout.Crest.m, height: Theme.Layout.Crest.m)
        .background(palette.ink.opacity(0.15), in: Circle())
        .clipShape(.circle)
        .accessibilityHidden(true)
    }

    /// The player's name, pinned under the sheet's top edge once the header
    /// has scrolled away, with their photo where there is one. VoiceOver
    /// reads the header instead.
    private func compactBar(_ palette: Theme.HeroPalette) -> some View {
        let opacity: Double = compactBarOpacity
        return HStack(spacing: Theme.Grid.x1) {
            if headshotSource.hasPhoto {
                compactHeadshot(palette)
            }

            Text(player.name)
                .font(Theme.Typography.headline)
            if !number.isEmpty {
                Text("#\(number)")
                    .font(Theme.Typography.rowFigure)
                    .foregroundStyle(palette.secondaryInk)
            }
        }
        .lineLimit(1)
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .foregroundStyle(palette.ink)
        // Clear of the close button, and centred.
        .padding(.horizontal, Self.closeInset + Theme.Layout.minimumHitTarget + Theme.Grid.x1)
        .frame(maxWidth: .infinity)
        // Level with the close button.
        .frame(height: Theme.Layout.minimumHitTarget)
        .padding(.top, Self.closeInset)
        .padding(.bottom, Theme.Grid.x1)
        .background(palette.fill)
        .opacity(opacity)
        .animation(settings.reduceMotion ? Theme.Motion.reducedFade : nil, value: opacity)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// The sheet's one close control: glass tinted for the team colour it
    /// floats on, over the hero and the compact bar alike. Pinned to its
    /// 44 pt circle, which the compact bar is measured around.
    private func closeButton(_ palette: Theme.HeroPalette) -> some View {
        ChromeButton(
            systemImage: "xmark",
            label: "Close",
            style: .onTeam(fillHex: palette.fillHex),
            identifier: "playerDetail.close"
        ) {
            dismiss()
        }
        .dynamicTypeSize(.large)
        .padding(Self.closeInset)
    }

    // MARK: Key stats

    /// The chips across the hero's foot.
    private struct HeroKeyStats {
        /// Figures too wide to share a row, each on its own.
        var wide: [KeyStat] = []
        var chips: [KeyStat] = []
        /// Whether these stand in for figures still loading.
        var isPlaceholder = false

        var isEmpty: Bool { wide.isEmpty && chips.isEmpty }
    }

    /// Stand-in chips and rows while a line with nothing to lay out yet
    /// (football's, soccer's without roster totals) loads.
    private static var skeletonStats: [KeyStat] {
        Array(
            repeating: KeyStat(label: "STAT", spokenTitle: "Statistic", cell: .stat(title: "Statistic", info: "00.0")),
            count: 4
        )
    }

    /// The key statistics for the player's sport and position
    /// (`featuredStatistics`), or the summed game log's headline figures
    /// where that stands in for the season; none for a season with nothing
    /// in it or one that didn't load.
    private var heroKeyStats: HeroKeyStats {
        switch seasonContent {
        case .loadFailed, .message, .noFigures:
            return HeroKeyStats()
        case .skeleton:
            return HeroKeyStats(chips: Self.skeletonStats, isPlaceholder: true)
        case .logTotals:
            let chips: [KeyStat] = logTotalChips.map { stat in
                KeyStat(
                    label: stat.abbreviation,
                    spokenTitle: stat.label,
                    cell: .stat(title: stat.label, info: stat.display)
                )
            }
            return HeroKeyStats(chips: chips)
        case .figures(let placeholder):
            let featured = statistics.featuredCells(for: player.featuredStatistics)
            let wide: [KeyStat] = featured.filter { $0.feature.spansRow }.map { KeyStat($0) }
            let chips: [KeyStat] = featured.filter { !$0.feature.spansRow }.map { KeyStat($0) }
            return HeroKeyStats(wide: wide, chips: chips, isPlaceholder: placeholder)
        }
    }

    /// The season the hero's numbers are from, when it isn't the current
    /// one: "2025 season · 2026 not started".
    private var seasonNote: String? {
        guard !fallbackSeason.isEmpty, statisticsSeason == fallbackSeason, !currentSeason.isEmpty else {
            return nil
        }
        return playerSeasonFallbackNote(shown: seasonLabel(statisticsSeason), current: seasonLabel(currentSeason))
    }

    /// A season as the picker shows it; its value where the list lacks it.
    private func seasonLabel(_ value: String) -> String {
        seasons.first(where: { $0.value == value })?.label ?? value
    }

    /// The note and the chips, in one glass container.
    @ViewBuilder
    private func heroStats(_ palette: Theme.HeroPalette) -> some View {
        let stats: HeroKeyStats = heroKeyStats
        let note: String? = seasonNote
        if note != nil || !stats.isEmpty {
            GlassEffectContainer(spacing: Theme.Layout.groupGap) {
                VStack(spacing: Theme.Grid.x2) {
                    if let note {
                        seasonNoteChip(note, palette)
                    }
                    if !stats.isEmpty {
                        statChips(stats)
                    }
                }
            }
        }
    }

    private func seasonNoteChip(_ note: String, _ palette: Theme.HeroPalette) -> some View {
        Text(note)
            .font(Theme.Typography.label)
            .multilineTextAlignment(.center)
            .padding(.horizontal, Theme.Grid.x2)
            .padding(.vertical, Theme.Grid.x1)
            .frame(minHeight: Theme.Layout.Control.pill)
            .chromeGlass(.onTeam(fillHex: palette.fillHex), in: Capsule(), interactive: false)
            .accessibilityIdentifier("playerDetail.seasonNote")
    }

    /// The key numbers as equal chips, four to a row, or two at
    /// accessibility sizes, without a lone chip on a row of its own where
    /// one fewer column avoids it (`PlayerSheetGrid.columnCount`).
    private func statChips(_ stats: HeroKeyStats) -> some View {
        let fitting: Int = dynamicTypeSize.isAccessibilitySize ? 2 : 4
        let columns: Int = min(
            max(stats.chips.count, 1),
            PlayerSheetGrid.columnCount(fitting: fitting, cells: stats.chips.count)
        )
        let rows: [[KeyStat]] = playerSheetRows(stats.chips, across: columns)
        let chips = VStack(spacing: Theme.Layout.groupGap) {
            ForEach(Array(stats.wide.enumerated()), id: \.offset) { _, stat in
                HeroKeyStatChip(stat: stat)
            }

            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                HStack(spacing: Theme.Layout.groupGap) {
                    ForEach(Array(row.enumerated()), id: \.offset) { _, stat in
                        HeroKeyStatChip(stat: stat)
                    }
                }
            }
        }
        return Group {
            if stats.isPlaceholder {
                chips
                    .loadingPlaceholder()
            } else {
                chips
            }
        }
    }

    // MARK: Page

    /// The sections on the page, which rises over the hero in the team's
    /// faint light, its top rounded in light mode as the team page's is
    /// (T-4). Each is a heading on the page over its cards. No glass: this
    /// scrolls (B1).
    private var page: some View {
        VStack(spacing: Theme.Layout.sectionGap) {
            statisticsSection

            // No log to show for a season with no games yet: the stats
            // card already says so. A failed load may still have games.
            if !player.playerID.isEmpty && !(loaded && statistics.seasonState == .noFigures) {
                gameLogSection
            }

            if !facts.isEmpty {
                aboutSection
            }
        }
        // A column on an iPad's page sheet, where a row of stats ran
        // 1,300 pt wide (B-14): 640 pt in regular width (P11). A no-op on
        // an iPhone.
        .readableContentWidth(columnWidth)
        .padding(Theme.Layout.screenMargin(horizontalSizeClass))
        .padding(.bottom, Theme.Grid.x3)
        // Tall enough to scroll the header fully away and to cover the
        // hero's overscroll, however short the page (P10).
        .frame(maxWidth: .infinity, minHeight: pageMinimumHeight, alignment: .top)
        .ambientPage(fillHex: TeamColors.fillHex(for: team))
    }

    /// A section's card, on the page cards' surface (B-7). `ledByGroup`
    /// for one that opens on a group's label, whose row brings its own
    /// room above.
    private func card<Content: View>(
        ledByGroup: Bool = false,
        @ViewBuilder _ content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: Theme.Layout.groupGap) {
            content()
        }
        .padding(.horizontal, Theme.Layout.cardPadding)
        .padding(.top, ledByGroup ? Theme.Grid.x1 : Theme.Layout.cardPadding)
        .padding(.bottom, Theme.Layout.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .contentCard()
    }

    /// A line in place of a card's content: one row tall, in the metadata
    /// grey.
    private func oneLine(_ message: String) -> some View {
        Text(message)
            .font(Theme.Typography.metadata)
            .foregroundStyle(Theme.Palette.metadata)
            .frame(maxWidth: .infinity, minHeight: Theme.Layout.Row.single, alignment: .leading)
    }

    // MARK: Season stats

    /// What the Season Stats card shows, which also decides the hero's
    /// chips.
    private enum SeasonContent {
        /// The fetch failed, or answered without its season list (P8).
        case loadFailed
        /// Nothing to lay out yet: stand-ins.
        case skeleton
        /// The season summed from the game log (`logTotals`).
        case logTotals
        /// A line in place of the statistics.
        case message(String)
        /// A season with nothing recorded in it.
        case noFigures
        /// The season's line, or while it loads the placeholder line in
        /// its layout (D-7).
        case figures(placeholder: Bool)
    }

    private var seasonContent: SeasonContent {
        if loaded && statistics.seasonState == .loadFailed {
            // Not "No stats yet": the feed didn't answer (P8).
            return .loadFailed
        }
        if allCells.isEmpty {
            if !loaded {
                return .skeleton
            }
            if !logTotals.isEmpty {
                return .logTotals
            }
            if gameLogIsCurrent && !gameLog.rows.isEmpty {
                return .message("Season totals aren't published yet. Recent games are below.")
            }
            if !gameLogIsCurrent && !player.playerID.isEmpty {
                // The game log is on its way, and may hold the season.
                return .skeleton
            }
            return .message(statistics.message ?? "No season statistics are available for this player yet.")
        }
        if !loaded {
            return .figures(placeholder: true)
        }
        return statistics.seasonState == .noFigures ? .noFigures : .figures(placeholder: false)
    }

    /// Whether the card opens on a stat group's label.
    private var seasonCardLedByGroup: Bool {
        switch seasonContent {
        case .skeleton, .figures:
            return true
        case .loadFailed, .logTotals, .message, .noFigures:
            return false
        }
    }

    private var statisticsSection: some View {
        VStack(alignment: .leading, spacing: Theme.Layout.headerToContent) {
            PageSectionHeader("Season Stats") {
                // Whenever a season is known, even after a failed load
                // (P8).
                if !seasons.isEmpty {
                    seasonMenu
                }
            }
            .accessibilityElement(children: .contain)
            .accessibilityIdentifier("playerDetail.section")

            card(ledByGroup: seasonCardLedByGroup) {
                statisticsContent
            }
            .motionAnimation(Theme.Motion.stateChange, value: loaded)
            .motionAnimation(Theme.Motion.stateChange, value: showsAllStats)
        }
    }

    /// The seasons the splits feed offers, newest first, as a menu in the
    /// section's heading. Picking one reloads the season stats and the game
    /// log for it.
    private var seasonMenu: some View {
        let label: String = seasonLabel(season)
        return Menu {
            Picker("Season", selection: $season) {
                ForEach(seasons) { option in
                    Text(option.label)
                        .tag(option.value)
                }
            }
        } label: {
            HStack(spacing: Theme.Grid.half) {
                Text(label)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.footnote.weight(.semibold))
                    .imageScale(.small)
                    .accessibilityHidden(true)
            }
            .font(Theme.Typography.headerLink.monospacedDigit())
            .foregroundStyle(Theme.Palette.link)
            .lineLimit(1)
            .frame(minHeight: Theme.Layout.minimumHitTarget)
            .contentShape(.rect)
        }
        .accessibilityLabel(Text("Season"))
        .accessibilityValue(Text(label))
        .accessibilityIdentifier("playerDetail.season")
    }

    // MARK: Game log

    /// The season the game log is fetched for once the statistics have
    /// said which season they show: empty for the feed's current season,
    /// `nil` until then. It waits for its card to scroll into view, unless
    /// the season has no statistics, when the log may stand in for them
    /// (`logTotals`).
    private var gameLogRequest: String? {
        guard loaded, gameLogVisible || allCells.isEmpty else { return nil }
        return statisticsSeason == currentSeason ? "" : statisticsSeason
    }

    /// Whether `gameLog` is the answer to the current `gameLogRequest`,
    /// not still another season's.
    private var gameLogIsCurrent: Bool {
        gameLog.loaded && gameLogAnswers != nil && gameLogAnswers == gameLogRequest
    }

    /// How many games the log card lists.
    private static var gameLogLimit: Int { 5 }

    /// The `task` id the game log loads under: the season it asks for and
    /// the Retry count.
    private var gameLogTaskID: String {
        let request = gameLogRequest.map { "season:" + $0 } ?? "waiting"
        return request + "#" + String(gameLogAttempt)
    }

    /// The player's five most recent games in the season shown, fetched
    /// only once the section scrolls into view, under a heading that
    /// counts the games it lists (P7).
    private var gameLogSection: some View {
        VStack(alignment: .leading, spacing: Theme.Layout.headerToContent) {
            PageSectionHeader(gameLogCardTitle(shown: gameLog.loaded ? min(gameLog.rows.count, Self.gameLogLimit) : nil))

            PlayerGameLogView(
                log: gameLog,
                limit: Self.gameLogLimit,
                accent: accentColor,
                league: team.league,
                onRetry: { gameLogAttempt += 1 }
            )
            .motionAnimation(Theme.Motion.stateChange, value: gameLog.loaded)
            .padding(.horizontal, Theme.Layout.cardPadding)
            .padding(.vertical, Theme.Grid.x1)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentCard()
        }
        .onScrollVisibilityChange(threshold: 0.1) { visible in
            if visible {
                gameLogVisible = true
            }
        }
        .task(id: gameLogTaskID) {
            await loadGameLog()
        }
    }

    private func loadGameLog() async {
        guard let request = gameLogRequest else { return }
        gameLog.loaded = false
        let log = await downloadGameLog(
            athlete: player.playerID,
            league: team.league,
            season: request.isEmpty ? nil : request
        )
        // A newer season has taken over.
        guard !Task.isCancelled else { return }
        gameLog = log
        gameLogAnswers = request
    }

    /// Every cell in the grid, in reading order.
    private var allCells: [PlayerSheetCell] {
        statistics.sections.flatMap(\.rows).flatMap { $0 }
    }

    /// The season summed from the game log, for a season the feed has no
    /// statistics for but has logged games in (`summedTotals`): an NFL
    /// receiver with no catches yet has no splits, only his games.
    private var logTotals: [PlayerSeasonStat] {
        gameLogIsCurrent ? gameLog.summedTotals : []
    }

    /// The summed log's headline figures, four at most: the hero's chips.
    private var logTotalChips: [PlayerSeasonStat] {
        let headline = Set(gameLog.headlineColumns.map(\.id))
        return Array(logTotals.filter { headline.contains($0.id) }.prefix(4))
    }

    /// Every other count in the summed log that isn't zero: the card's
    /// rows.
    private var logTotalRows: [PlayerSheetCell] {
        let chipIDs = Set(logTotalChips.map(\.id))
        return logTotals
            .filter { !chipIDs.contains($0.id) }
            .map { PlayerSheetCell.stat(title: $0.label, info: $0.display) }
            .filter { !$0.isEmptyFigure }
    }

    @ViewBuilder
    private var statisticsContent: some View {
        switch seasonContent {
        case .loadFailed:
            loadFailedRow
        case .skeleton:
            statisticsSkeleton
        case .logTotals:
            logTotalsBody
        case .message(let text):
            oneLine(text)
        case .noFigures:
            noFiguresState
        case .figures(let placeholder):
            if placeholder {
                statisticsBody
                    .loadingPlaceholder()
            } else {
                statisticsBody
            }
        }
    }

    /// The season's line in titled groups of labelled rows, a rate with a
    /// bar in the team's accent, less the key statistics the hero's chips
    /// already show. Zero rows, and groups of nothing but, wait behind
    /// "Show all stats" at the end (P2, `statGroups(excluding:)`).
    private var statisticsBody: some View {
        let featured = statistics.featuredCells(for: player.featuredStatistics)
        var groups: PlayerSheetStatGroups = statistics.statGroups(excluding: featured)
        if groups.all.isEmpty {
            // Every figure is a chip above (a keeper's four from the
            // athlete document): the card lists them in full rather than
            // stand empty.
            groups = statistics.statGroups(excluding: [])
        }
        // The placeholder line, all zeros, keeps its full layout while the
        // real one loads.
        let sections: [PlayerSheetGrid.Section] = showsAllStats || !loaded ? groups.all : groups.shown
        let hidden: Int = groups.hiddenCount
        return VStack(alignment: .leading, spacing: Theme.Layout.groupGap) {
            statSectionList(sections)

            if let message = statistics.message {
                oneLine(message)
            }

            if loaded && hidden > 0 {
                showAllStatsLink(hidden: hidden)
            }
        }
    }

    /// The stat groups one under another, or two across on an iPad
    /// (`groupsInTwoColumns`, P11).
    @ViewBuilder
    private func statSectionList(_ sections: [PlayerSheetGrid.Section]) -> some View {
        if groupsInTwoColumns && sections.count > 1 {
            LazyVGrid(
                columns: Array(
                    repeating: GridItem(.flexible(), spacing: Theme.Layout.cardGap, alignment: .top),
                    count: 2
                ),
                alignment: .leading,
                spacing: Theme.Layout.groupGap
            ) {
                ForEach(Array(sections.enumerated()), id: \.offset) { _, section in
                    statSection(section)
                }
            }
        } else {
            ForEach(Array(sections.enumerated()), id: \.offset) { _, section in
                statSection(section)
            }
        }
    }

    /// Opens, and closes again, the rows "Show all stats" holds back: the
    /// zeros, and the groups of nothing but (P2).
    private func showAllStatsLink(hidden: Int) -> some View {
        HeaderLink(
            showsAllStats ? "Show fewer stats" : "Show all stats (\(hidden) more)",
            showsChevron: false,
            identifier: "playerDetail.showAllStats"
        ) {
            showsAllStats.toggle()
        }
        .frame(maxWidth: .infinity)
    }

    /// The logged games summed (`logTotals`): a line saying how many, over
    /// any count that isn't zero and isn't one of the hero's chips, as
    /// rows.
    private var logTotalsBody: some View {
        let rows: [PlayerSheetCell] = logTotalRows
        return VStack(alignment: .leading, spacing: Theme.Layout.groupGap) {
            Label(gameLogTotalsCaption(games: gameLog.rows.count), systemImage: "sum")
                .font(Theme.Typography.metadata)
                .foregroundStyle(Theme.Palette.metadata)

            if !rows.isEmpty {
                statSection(PlayerSheetGrid.Section(title: nil, rows: [rows]))
            }
        }
    }

    /// A group of the line under its label, in sentence case: each
    /// statistic a row on the inset surface, its figure trailing.
    private func statSection(_ section: PlayerSheetGrid.Section) -> some View {
        let cells: [PlayerSheetCell] = Array(section.rows.joined())
        return VStack(alignment: .leading, spacing: 0) {
            if let title = section.title {
                GroupHeader(title)
            }

            VStack(spacing: 0) {
                ForEach(Array(cells.enumerated()), id: \.offset) { index, cell in
                    if index > 0 {
                        Divider()
                    }
                    StatRow(cell: cell, accent: accentColor)
                }
            }
            .padding(.horizontal, Theme.Layout.cardPadding)
            .background(Theme.Surface.insetCard, in: Theme.Radius.innerShape)
        }
    }

    /// The season before the one shown, if the picker offers one.
    private var earlierSeason: AthleteSeason? {
        playerSheetEarlierSeason(than: statisticsSeason, in: seasons)
    }

    /// A season the player has no figures in (`hasNoFigures`), as a
    /// college line reads before tip-off or an injured pitcher's all year:
    /// one short statement in place of a grid of zeros, and for the current
    /// season a way to the one before. The sheet opens here only when no
    /// earlier season has figures (`playerSheetOpeningFallback`); the
    /// season menu above stays.
    private var noFiguresState: some View {
        let current = statisticsSeason == currentSeason
        let title: String = current ? "No stats yet this season" : "No stats for this season"
        let detail: String = current
            ? "Nothing has been recorded for this player so far this season."
            : "Nothing was recorded for this player that season."
        let earlier: AthleteSeason? = current ? earlierSeason : nil
        return VStack(spacing: Theme.Grid.x1) {
            VStack(spacing: Theme.Grid.half) {
                Image(systemName: "chart.bar.xaxis")
                    .font(.title2)
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                    .padding(.bottom, Theme.Grid.half)

                Text(title)
                    .font(Theme.Typography.headline)

                Text(detail)
                    .font(Theme.Typography.metadata)
                    .foregroundStyle(Theme.Palette.metadata)
            }
            .multilineTextAlignment(.center)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("playerDetail.noStats")

            if let earlier {
                HeaderLink("Show \(earlier.label) Season", identifier: "playerDetail.earlierSeason") {
                    season = earlier.value
                }
            }
        }
        .padding(.vertical, Theme.Grid.x1)
        .frame(maxWidth: .infinity)
    }

    /// A season whose statistics didn't load: the fetch failed, or the feed
    /// answered without its season list (P8). One line saying so, with a
    /// Retry that fetches the season again (and the game log, if that
    /// failed too). The season menu above stays whenever a season is
    /// known.
    private var loadFailedRow: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout(alignment: .center, spacing: Theme.Grid.x1))
        return layout {
            oneLine("Couldn't load this season's stats.")
                .accessibilityIdentifier("playerDetail.loadFailed")

            HeaderLink("Retry", showsChevron: false, identifier: "playerDetail.retry") {
                statisticsAttempt += 1
                if gameLog.loadFailed {
                    gameLogAttempt += 1
                }
            }
        }
    }

    /// A stand-in group while a line with nothing to lay out yet loads.
    private var statisticsSkeleton: some View {
        statSection(PlayerSheetGrid.Section(title: "Statistics", rows: [Self.skeletonStats.map(\.cell)]))
            .loadingPlaceholder()
    }

    // MARK: About

    /// The biography facts with something in them, less "N/A"s and
    /// Position (`aboutFacts`). With none left the About section is hidden.
    private var facts: [(title: String, info: String)] {
        player.about.aboutFacts
    }

    /// The facts as tiles, each with its symbol: two across at the default
    /// text size, one at the largest.
    private var aboutSection: some View {
        VStack(alignment: .leading, spacing: Theme.Layout.headerToContent) {
            PageSectionHeader("About")

            card {
                LazyVGrid(
                    columns: [
                        GridItem(.adaptive(minimum: factMinimumWidth), spacing: Theme.Layout.groupGap, alignment: .top),
                    ],
                    alignment: .leading,
                    spacing: Theme.Layout.groupGap
                ) {
                    ForEach(Array(facts.enumerated()), id: \.offset) { _, fact in
                        FactTile(title: fact.title, value: fact.info)
                    }
                }
            }
        }
    }
}

// MARK: - Cells

/// What a key-stat chip shows: its short label ("Goals", "PPG"), what
/// VoiceOver calls it, and the cell its figure comes from.
private struct KeyStat {
    var label: String
    var spokenTitle: String
    var cell: PlayerSheetCell
}

extension KeyStat {
    init(_ featured: PlayerSheetFeaturedCell) {
        self.init(label: featured.feature.abbreviation, spokenTitle: featured.spokenTitle, cell: featured.cell)
    }
}

/// A key statistic on the hero: its figure over its short label on the
/// hero chips' glass. VoiceOver reads it as one element, "Goals, 7".
private struct HeroKeyStatChip: View {
    let stat: KeyStat

    var body: some View {
        let value = stat.cell.displayValue
        HeroStatChip(figure: value, label: stat.label)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(stat.spokenTitle))
            .accessibilityValue(Text(value))
    }
}

/// A season statistic as a row: its label leading, the figure trailing in
/// tabular digits, a rate's bar in the team's accent beneath (only over
/// enough attempts, P3), a card beside a booking. One row tall, or a step
/// taller with a bar. Stacked at accessibility sizes so neither truncates;
/// VoiceOver reads label and figure as one element.
private struct StatRow: View {
    let cell: PlayerSheetCell
    let accent: Color

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    var body: some View {
        let value = cell.displayValue
        let fraction: Double? = cell.barFraction
        let stacked = dynamicTypeSize.isAccessibilitySize
        let layout = stacked
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Theme.Grid.half))
            : AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: Theme.Grid.x1))
        VStack(alignment: .leading, spacing: Theme.Grid.x1) {
            layout {
                HStack(spacing: Theme.Grid.x1) {
                    if let glyph = cell.glyph {
                        BookingCardGlyph(glyph: glyph)
                    }
                    Text(cell.title)
                        .font(Theme.Typography.body)
                }
                if !stacked {
                    Spacer(minLength: Theme.Grid.x1)
                }
                Text(value)
                    .font(Theme.Typography.rowFigure)
                    .multilineTextAlignment(stacked ? .leading : .trailing)
            }

            if let fraction {
                StatPercentageView(fraction: fraction, color: accent)
            }
        }
        .padding(.vertical, Theme.Grid.x1)
        .frame(
            maxWidth: .infinity,
            minHeight: fraction == nil ? Theme.Layout.Row.single : Theme.Layout.Row.double,
            alignment: .leading
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(cell.title))
        .accessibilityValue(Text(value))
    }
}

/// A referee's card beside a booking row: yellow or red. Decorative: the
/// row's label says which.
private struct BookingCardGlyph: View {
    let glyph: PlayerStatGlyph

    @ScaledMetric(relativeTo: .body) private var height: CGFloat = Theme.Grid.x2

    var body: some View {
        Theme.Radius.badgeShape
            .fill(glyph == .yellowCard ? Color.yellow : Color.red)
            .frame(width: height * 0.75, height: height)
            .rotationEffect(.degrees(8))
            .accessibilityHidden(true)
    }
}

/// A biography fact as a tile: its symbol, the label over the value, and a
/// nationality's flag where the country maps to one (`countryFlag`).
/// VoiceOver reads label and value, without the flag, as one element.
private struct FactTile: View {
    let title: String
    let value: String

    @ScaledMetric(relativeTo: .body) private var iconWidth: CGFloat = Theme.Grid.x3

    /// The value as shown: a nationality led by its flag.
    private var shownValue: String {
        guard title == "Citizenship" || title == "Birth Country",
              let flag = countryFlag(value)
        else { return value }
        return "\(flag) \(value)"
    }

    var body: some View {
        HStack(alignment: .top, spacing: Theme.Grid.x1) {
            Image(systemName: playerFactSymbol(title))
                .font(Theme.Typography.body)
                .foregroundStyle(.secondary)
                .frame(width: iconWidth)

            VStack(alignment: .leading, spacing: Theme.Grid.textPair) {
                Text(title)
                    .font(Theme.Typography.label)
                    .foregroundStyle(Theme.Palette.metadata)
                Text(shownValue)
                    .font(Theme.Typography.headline)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(Theme.Layout.cardPadding)
        .background(Theme.Surface.insetCard, in: Theme.Radius.innerShape)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(title))
        .accessibilityValue(Text(value))
    }
}
