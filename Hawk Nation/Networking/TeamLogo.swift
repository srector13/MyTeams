//
//  TeamLogo.swift
//  myTeams
//
//  Created by Stephen Rector on 9/27/26.
//  Copyright © 2026 Stephen Rector. All rights reserved.
//

import SwiftUI
import UIKit
import os

/// PROBE ONLY (screenshot branch): each step of a crest's tap, to the log.
enum LinkTrace {
    static let log = Logger(subsystem: "com.myTeams", category: "links")
    static let mode = ProcessInfo.processInfo.environment["MYTEAMS_LINK_MODE"] ?? "default"
    static func add(_ line: String) {
        log.notice("LINK \(line, privacy: .public)")
    }
}

// MARK: - Team logo

/// A team's crest, for any team ESPN lists.
///
/// Resolves, in order:
/// 1. the crest stored in `LogoStore` (for the chosen variant);
/// 2. the crest from ESPN's CDN, sized through the combiner, via the same
///    cache `RemoteImage` gives headshots — and stored for next time;
/// 3. while that loads or if it fails: the stored default crest, then the
///    bundled asset (only the seed teams have one), then a `MonogramTeam`.
///
/// The dark crest is used in Dark Mode when the feed lists one; callers that
/// sit the crest on a team-coloured background choose with `forceVariant`.
/// A crest with no dark variant whose main colour would sink into Dark
/// Mode's cards (a navy or purple crest) gets a thin light outline, where
/// the app supplies the rule (`crestOutlineRule`); the widget draws none.
///
/// In the app a crest is a link to its team's page (`openTeamLink`).
struct TeamLogo: View {
    let team: TeamRef
    let size: CGFloat
    /// The variant to draw regardless of the colour scheme. A `.dark` request
    /// for a team with no dark crest draws the default one.
    var forceVariant: LogoVariant?

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.crestOutlineRule) private var outlineRule

    /// Bumped when a crest lands in `LogoStore`, so the body reads it again.
    @State private var storeRevision = 0

    init(team: TeamRef, size: CGFloat, forceVariant: LogoVariant? = nil) {
        self.team = team
        self.size = size
        self.forceVariant = forceVariant
    }

    private var variant: LogoVariant {
        let wanted = forceVariant ?? (colorScheme == .dark ? .dark : .default)
        return wanted == .dark && LogoStore.sourceURL(for: team, variant: .dark) == nil ? .default : wanted
    }

    var body: some View {
        let _ = storeRevision
        let chosen = variant
        let outlined = forceVariant == nil
            && colorScheme == .dark
            && chosen == .default
            && (outlineRule?(team) ?? false)
        Group {
            if let stored = LogoStore.image(for: team, variant: chosen) {
                Image(uiImage: stored)
                    .resizable()
            } else if let remote = LogoStore.combinerURL(team, size: Int(max(64, size * 3)), variant: chosen) {
                RemoteImage(url: remote, showsProgress: false) {
                    offlineFallback
                }
            } else {
                offlineFallback
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .modifier(CrestOutline(isOn: outlined))
        .frame(width: size, height: size)
        .task(id: "\(team.id)|\(chosen.rawValue)") {
            guard LogoStore.url(for: team, variant: chosen) == nil else { return }
            if await LogoStore.prefetched(team, variant: chosen) {
                storeRevision += 1
            }
        }
        .accessibilityHidden(true)
        .teamLink(team, size: size)
    }

    /// What shows while the remote crest loads, or when there is none.
    @ViewBuilder
    private var offlineFallback: some View {
        if let stored = LogoStore.image(for: team, variant: .default) {
            Image(uiImage: stored)
                .resizable()
        } else if let asset = team.logoAsset {
            Image(asset)
                .resizable()
        } else {
            MonogramTeam(team: team, size: size)
        }
    }
}

extension EnvironmentValues {
    /// Whether a crest with no dark variant needs `TeamLogo`'s light outline
    /// in Dark Mode. The app measures the stored crest (`BarCrest`); `nil`,
    /// as in the widget, draws none.
    @Entry var crestOutlineRule: (@MainActor @Sendable (TeamRef) -> Bool)? = nil
}

// MARK: - Team links

extension EnvironmentValues {
    /// Opens a team's page from its crest: every `TeamLogo` under it is a
    /// link to its team. `nil`, as in the widget and wherever a crest is a
    /// picture or part of a control (a picker's row, a tab, a watermark),
    /// leaves the crest a picture. The app sets it (`Home`), and a sheet
    /// wraps it to close itself first (`teamLinksCloseSheet`).
    @Entry var openTeamLink: (@MainActor (TeamRef) -> Void)? = nil

    /// The team whose page the crests are on: its own crest there opens
    /// nothing, the reader being on the page already.
    @Entry var teamLinkPageID: TeamRef.ID? = nil
}

/// The rules of a crest as a link to its team's page.
enum TeamLink {
    /// The smallest side of a crest's tap area: smaller crests are tapped
    /// through a wider square, up to `maximumOutset` a side.
    static let minimumTarget: CGFloat = 44

    /// The most a crest's tap area grows past each edge, so that two
    /// crests stacked in a row don't take each other's taps.
    static let maximumOutset: CGFloat = 8

    /// Whether `team`'s crest opens its page, on the page of `pageID`:
    /// a team ESPN has a page for (a numeric id; a stand-in drawn for an
    /// opponent the feed gave no id is named by its name), and not the
    /// team whose page it's already on.
    static func opens(_ team: TeamRef, onPage pageID: TeamRef.ID?) -> Bool {
        guard !team.espnID.isEmpty, team.espnID.allSatisfy({ $0.isASCII && $0.isNumber }) else { return false }
        return team.id != pageID
    }

    /// How far a crest of `size` is tapped past each of its edges.
    static func outset(forSize size: CGFloat) -> CGFloat {
        min(max((minimumTarget - size) / 2, 0), maximumOutset)
    }

    /// How long after a tap on a sheet's crest the team's page opens, at
    /// the earliest: long enough for the sheet to have closed, however
    /// early it reports that it has.
    static let closingTime: Duration = .milliseconds(900)

    /// The least a closed sheet is given before the page opens under it.
    static let restAfterClosing: Duration = .milliseconds(350)

    /// How long a sheet that has just disappeared is given before the
    /// team's page opens, `sinceTap` after the tap that closed it: what is
    /// left of `closingTime`, and never less than `restAfterClosing`.
    static func settle(sinceTap: Duration) -> Duration {
        max(closingTime - sinceTap, restAfterClosing)
    }
}

/// A crest's tap: opens its team's page through `openTeamLink`. Inside a
/// row or card that is itself a button, the tap on the crest is the
/// crest's, and everywhere else on the row the row's.
private struct TeamLinkTap: ViewModifier {
    let team: TeamRef
    let size: CGFloat

    @Environment(\.openTeamLink) private var open
    @Environment(\.teamLinkPageID) private var pageID

    func body(content: Content) -> some View {
        if let open, TeamLink.opens(team, onPage: pageID) {
            content
                .contentShape(Rectangle().inset(by: -TeamLink.outset(forSize: size)))
                .onTapGesture {
                    LinkTrace.add("tap \(team.id) page=\(pageID ?? "nil")")
                    open(team)
                }
        } else {
            content
        }
    }
}

/// A sheet's crests close the sheet, then open the team's page under it.
/// The crest of the team whose page the sheet is over only closes it.
///
/// The page opens a moment after the sheet has gone, not as it goes: a
/// page pushed while a sheet was still closing (a game's sheet zooming
/// back to its card), or in the turn it disappeared, was dropped, and the
/// tap only closed the sheet (`TeamLink.settle`).
private struct TeamLinkSheet: ViewModifier {
    /// The team to open when the sheet has closed, and when it was tapped.
    @MainActor
    private final class Pending {
        var team: TeamRef?
        var tapped = ContinuousClock.now
    }

    @Environment(\.dismiss) private var dismiss
    @Environment(\.openTeamLink) private var open
    @Environment(\.teamLinkPageID) private var pageID

    @State private var pending = Pending()

    func body(content: Content) -> some View {
        content
            .environment(\.openTeamLink, closing)
            .environment(\.teamLinkPageID, nil)
            .onDisappear {
                LinkTrace.add("sheet disappear pending=\(pending.team?.id ?? "nil") open=\(open != nil)")
                guard let team = pending.team, let open else { return }
                pending.team = nil
                var wait = TeamLink.settle(sinceTap: ContinuousClock.now - pending.tapped)
                if LinkTrace.mode == "nowait" { wait = .zero }
                Task { @MainActor in
                    try? await Task.sleep(for: wait)
                    LinkTrace.add("sheet settled, opening \(team.id) after \(wait)")
                    open(team)
                }
            }
    }

    private var closing: (@MainActor (TeamRef) -> Void)? {
        guard open != nil else { return nil }
        let close = dismiss
        let outer = open
        let underneath = pageID
        let pending = pending
        return { team in
            LinkTrace.add("sheet closing for \(team.id) underneath=\(underneath ?? "nil") mode=\(LinkTrace.mode)")
            if LinkTrace.mode == "immediate", team.id != underneath {
                close()
                outer?(team)
                return
            }
            pending.team = team.id == underneath ? nil : team
            pending.tapped = .now
            close()
        }
    }
}

extension View {
    /// Makes a crest drawn without `TeamLogo` a link to `team`'s page, as
    /// `TeamLogo`'s own are.
    func teamLink(_ team: TeamRef, size: CGFloat) -> some View {
        modifier(TeamLinkTap(team: team, size: size))
    }

    /// The crests under this view are pictures, not links: a picker's
    /// rows, a control's own crest, a watermark.
    func withoutTeamLinks() -> some View {
        environment(\.openTeamLink, nil)
    }

    /// For the root of a sheet's content: its crests close the sheet
    /// before opening the team's page.
    func teamLinksCloseSheet() -> some View {
        modifier(TeamLinkSheet())
    }
}

// MARK: - Team tags

/// Telling apart two followed teams that go by one name and one crest: a
/// school's men's and women's basketball teams, or its basketball and
/// football teams. Each such team carries a short code for its league,
/// "MBB", "WBB", "FB", after its name or on its crest; a team nobody
/// could mistake for another carries none.
enum TeamTags {
    /// The code for a league's teams: college sport's own abbreviations
    /// where it has them, else the league's badge ("EPL", "UCL").
    static func code(for league: LeagueID) -> String {
        switch league {
        case .mensCollegeBasketball: "MBB"
        case .womensCollegeBasketball: "WBB"
        case .collegeFootball: "FB"
        default: league.badge
        }
    }

    /// What VoiceOver says for a code, where the code is an abbreviation.
    static func spoken(for league: LeagueID) -> String {
        switch league {
        case .mensCollegeBasketball: "men's basketball"
        case .womensCollegeBasketball: "women's basketball"
        case .collegeFootball: "football"
        default: league.descriptor.displayName
        }
    }

    /// The code of every team in `teams` that shares its full name with
    /// one in another league, by team id. Empty when every name is one
    /// team's alone.
    static func tags(for teams: [TeamRef]) -> [TeamRef.ID: String] {
        var tags: [TeamRef.ID: String] = [:]
        let sameName = Dictionary(grouping: teams) { TeamSearch.fold($0.displayName) }
        for group in sameName.values where Set(group.map(\.league)).count > 1 {
            for team in group {
                tags[team.id] = code(for: team.league)
            }
        }
        return tags
    }

    /// `name` with the team's code after it, "Jayhawks WBB"; `name` alone
    /// for a team with none.
    static func name(_ name: String, tag: String?) -> String {
        guard let tag, !tag.isEmpty else { return name }
        return "\(name) \(tag)"
    }

    /// A team's label under its tab. A team with a code goes by its
    /// abbreviation and the code, "KU WBB" beside "KU MBB": short enough
    /// that the bar never cuts the code off, and the same shape for each
    /// of the school's teams, whose short names the feeds don't always
    /// agree on. Without an abbreviation, its short name and the code.
    static func tabLabel(for team: TeamRef, tag: String?) -> String {
        guard let tag, !tag.isEmpty else { return team.shortName }
        return name(team.abbreviation.isEmpty ? team.shortName : team.abbreviation, tag: tag)
    }
}

extension EnvironmentValues {
    /// The followed teams that need telling apart, and each one's code
    /// (`TeamTags.tags(for:)`). The app sets it from the favorites.
    @Entry var teamTags: [TeamRef.ID: String] = [:]
}

/// A team's code on its crest, where there is no name beside the crest to
/// put it after: a small capsule at the crest's lower trailing corner.
struct TeamTagBadge: View {
    let tag: String

    var body: some View {
        Text(tag)
            .font(.caption2.weight(.bold))
            .foregroundStyle(Color.black)
            .lineLimit(1)
            .fixedSize()
            .padding(.horizontal, 4)
            .padding(.vertical, 1)
            .background(Color.white, in: Capsule())
            // Up to the size a caption reaches at the large sizes; past
            // that it would cover the crest.
            .dynamicTypeSize(...DynamicTypeSize.xxLarge)
            .accessibilityHidden(true)
    }
}

extension View {
    /// Lays a team's code over the crest's lower trailing corner, when
    /// the team has one.
    @ViewBuilder
    func teamTagBadge(_ tag: String?) -> some View {
        if let tag, !tag.isEmpty {
            overlay(alignment: .bottomTrailing) {
                // Out past the crest's side, level with its foot, clear
                // of the line under it.
                TeamTagBadge(tag: tag)
                    .offset(x: 12, y: 0)
            }
        } else {
            self
        }
    }
}

/// A one-point light outline traced around a crest's shape: four offset
/// copies under it, as the bar's outlined crest is drawn.
private struct CrestOutline: ViewModifier {
    let isOn: Bool

    func body(content: Content) -> some View {
        if isOn {
            let ink = Color.white.opacity(0.85)
            content
                .shadow(color: ink, radius: 0, x: 1, y: 0)
                .shadow(color: ink, radius: 0, x: -1, y: 0)
                .shadow(color: ink, radius: 0, x: 0, y: 1)
                .shadow(color: ink, radius: 0, x: 0, y: -1)
        } else {
            content
        }
    }
}

// MARK: - Monogram

/// The badge drawn for a team with no crest: a disc in the team colour with
/// its abbreviation, or its sport's symbol when it has none (roadmap §4.4).
/// Deterministic: the same team always draws the same badge.
struct MonogramTeam: View {
    let team: TeamRef
    let size: CGFloat

    var body: some View {
        let fill = Color(hexString: TeamColors.fillHex(for: team))
        let ink = Color(hexString: TeamColors.monogramTextHex(for: team))
        ZStack {
            Circle()
                .fill(fill)
            if team.abbreviation.isEmpty {
                Image(systemName: TeamColors.symbolName(for: team.league.descriptor.kind))
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(ink)
                    .padding(size * 0.22)
            } else {
                // Proportional to the badge, not to Dynamic Type: the text
                // is part of the crest artwork (the one fixed size X-1 keeps).
                Text(team.abbreviation)
                    .font(.system(size: size * 0.38, weight: .bold, design: .rounded))
                    .foregroundStyle(ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.3)
                    .padding(size * 0.12)
            }
        }
        .frame(width: size, height: size)
        .accessibilityLabel(team.displayName)
    }
}

// MARK: - Colour helpers

/// Colour arithmetic for badges and crest backgrounds, on the feeds'
/// six-digit hex strings.
enum TeamColors {
    /// Fills for teams the feed gives no colour, picked by a stable hash of
    /// the team id. Dark enough that white reads on every one.
    static let fallbackFills = [
        "1F4E79", "7B1E3A", "2E5E3E", "5B2A86",
        "8A4B08", "1B5E6B", "6B1B1B", "3A3A6B",
    ]

    /// The relative luminance (WCAG 2) of a hex colour, 0 (black) to 1
    /// (white), or `nil` for anything that is not six hex digits.
    static func relativeLuminance(hex: String) -> Double? {
        let digits = hex.trimmingCharacters(in: .whitespacesAndNewlines).trimmingPrefix("#")
        guard digits.count == 6, let value = UInt32(digits, radix: 16) else { return nil }
        func linear(_ channel: UInt32) -> Double {
            let c = Double(channel & 0xFF) / 255
            return c <= 0.03928 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * linear(value >> 16) + 0.7152 * linear(value >> 8) + 0.0722 * linear(value)
    }

    /// The WCAG contrast ratio of two hex colours, 1 to 21.
    static func contrastRatio(_ first: String, _ second: String) -> Double? {
        guard let a = relativeLuminance(hex: first), let b = relativeLuminance(hex: second) else { return nil }
        return (max(a, b) + 0.05) / (min(a, b) + 0.05)
    }

    /// The badge fill: the team colour, or a hash-picked fallback.
    static func fillHex(for team: TeamRef) -> String {
        if relativeLuminance(hex: team.colorHex) != nil { return team.colorHex }
        return fallbackFills[Int(stableHash(team.id) % UInt64(fallbackFills.count))]
    }

    /// The badge's text colour: the team's alternate colour when it stands
    /// out from the fill (contrast 3:1 or better, WCAG's large-text bar),
    /// otherwise white or black, whichever contrasts more.
    static func monogramTextHex(for team: TeamRef) -> String {
        let fill = fillHex(for: team)
        if let ratio = contrastRatio(team.alternateColorHex, fill), ratio >= 3 {
            return team.alternateColorHex
        }
        let white = contrastRatio("FFFFFF", fill) ?? 21
        let black = contrastRatio("000000", fill) ?? 1
        return white >= black ? "FFFFFF" : "000000"
    }

    /// The crest variant to draw over a background of `backgroundHex` (the
    /// page header draws the crest over the team's own colour): the dark
    /// crest on a dark background (luminance under 0.5), when there is one.
    static func logoVariant(for team: TeamRef, onBackground backgroundHex: String) -> LogoVariant {
        guard LogoStore.sourceURL(for: team, variant: .dark) != nil,
              let luminance = relativeLuminance(hex: backgroundHex),
              luminance < 0.5
        else { return .default }
        return .dark
    }

    /// The grouped surfaces a team accent (a bar, a dash, a track's fill, a
    /// followed row's tint) is drawn on: the lighter of the two in light
    /// mode and the lighter of the two in dark (the inset card), which are
    /// the harder of each pair to stand out on.
    static let lightAccentSurfaceHex = "F2F2F7"
    static let darkAccentSurfaceHex = "2C2C2E"

    /// WCAG's bar for marks that aren't text (bars, rules, outlines).
    static let minimumAccentContrast = 3.0

    /// `hex` moved `fraction` of the way to `target`, channel by channel.
    static func mixHex(_ hex: String, toward target: String, by fraction: Double) -> String {
        func channels(_ hex: String) -> [Double]? {
            let digits = hex.trimmingCharacters(in: .whitespacesAndNewlines).trimmingPrefix("#")
            guard digits.count == 6, let value = UInt32(digits, radix: 16) else { return nil }
            return [Double((value >> 16) & 0xFF), Double((value >> 8) & 0xFF), Double(value & 0xFF)]
        }
        guard let from = channels(hex), let to = channels(target) else { return hex }
        let t = min(max(fraction, 0), 1)
        return zip(from, to)
            .map { String(format: "%02X", Int(($0 + ($1 - $0) * t).rounded())) }
            .joined()
    }

    /// A colour's hue in degrees, or `nil` for a grey (or not a colour).
    static func hue(hex: String) -> Double? {
        let digits = hex.trimmingCharacters(in: .whitespacesAndNewlines).trimmingPrefix("#")
        guard digits.count == 6, let value = UInt32(digits, radix: 16) else { return nil }
        let r = Double((value >> 16) & 0xFF) / 255
        let g = Double((value >> 8) & 0xFF) / 255
        let b = Double(value & 0xFF) / 255
        let high = max(r, g, b), low = min(r, g, b), spread = high - low
        guard spread > 0.08 else { return nil }
        let raw: Double
        if high == r { raw = (g - b) / spread }
        else if high == g { raw = (b - r) / spread + 2 }
        else { raw = (r - g) / spread + 4 }
        let degrees = raw * 60
        return degrees < 0 ? degrees + 360 : degrees
    }

    /// A team accent that reads on `surfaceHex` (3:1, `minimumAccentContrast`):
    /// the team colour when it already does; else its alternate colour when
    /// that does and is the same family of colour (within 30° of hue, so a
    /// navy's light blue, never a red's gold); else the team colour moved
    /// towards white on a dark surface, or black on a light one, until it
    /// does. Navy, the Royals' blue and the Jayhawks' blue vanish on a
    /// dark card at their own strength (1.0 to 1.9:1).
    static func accentHex(_ baseHex: String, alternate: String? = nil, on surfaceHex: String) -> String {
        if let ratio = contrastRatio(baseHex, surfaceHex), ratio >= minimumAccentContrast { return baseHex }
        if let alternate,
           let ratio = contrastRatio(alternate, surfaceHex), ratio >= minimumAccentContrast,
           let baseHue = hue(hex: baseHex), let alternateHue = hue(hex: alternate) {
            let gap = abs(baseHue - alternateHue)
            if min(gap, 360 - gap) <= 30 { return alternate }
        }
        let target = (relativeLuminance(hex: surfaceHex) ?? 0) < 0.5 ? "FFFFFF" : "000000"
        for step in 1...20 {
            let candidate = mixHex(baseHex, toward: target, by: Double(step) / 20)
            if let ratio = contrastRatio(candidate, surfaceHex), ratio >= minimumAccentContrast {
                return candidate
            }
        }
        return target
    }

    /// The team's accent for marks on content cards: `accentHex(_:alternate:on:)`
    /// against the light grouped surface in light mode and the dark one in
    /// dark mode, so a team-colour bar, dash, track or row tint stays
    /// visible in both.
    static func accent(for team: TeamRef) -> Color {
        let fill = fillHex(for: team)
        let alternate = team.alternateColorHex
        let light = accentHex(fill, alternate: alternate, on: lightAccentSurfaceHex)
        let dark = accentHex(fill, alternate: alternate, on: darkAccentSurfaceHex)
        let lightColor = UIColor(Color(hexString: light))
        let darkColor = UIColor(Color(hexString: dark))
        return Color(uiColor: UIColor { traits in
            traits.userInterfaceStyle == .dark ? darkColor : lightColor
        })
    }

    /// The SF Symbol badging a team with no abbreviation.
    static func symbolName(for kind: SportKind) -> String {
        switch kind {
        case .football: "football.fill"
        case .basketball: "basketball.fill"
        case .baseball: "baseball.fill"
        case .soccer: "soccerball"
        case .hockey: "hockey.puck.fill"
        case .other: "sportscourt.fill"
        }
    }

    /// FNV-1a over the UTF-8 bytes. `Hasher` is seeded per launch, so it
    /// cannot pick a colour that stays put.
    static func stableHash(_ string: String) -> UInt64 {
        string.utf8.reduce(0xcbf2_9ce4_8422_2325) { hash, byte in
            (hash ^ UInt64(byte)) &* 0x0000_0100_0000_01b3
        }
    }
}

// MARK: - OKLCH

/// Perceptual colour arithmetic for the hero and ambient light: a team
/// colour is darkened, lifted or drained of chroma in OKLCH, where a step
/// in lightness looks the same on a red as on a navy and the hue holds
/// still. Pure, like the rest of `TeamColors`, and shared with the widget.
extension TeamColors {
    /// A colour in OKLCH: lightness 0 (black) to 1 (white), chroma from 0
    /// (grey) to about 0.37, and hue in degrees, 0 up to 360.
    struct OKLCH: Equatable, Sendable {
        var lightness: Double
        var chroma: Double
        var hue: Double

        init(lightness: Double, chroma: Double, hue: Double) {
            self.lightness = lightness
            self.chroma = chroma
            self.hue = hue
        }
    }

    /// Below this chroma a colour is a grey, and its hue means nothing.
    static let minimumHueChroma = 0.02

    /// The widest OKLCH hue gap two colours can have and still be blended
    /// into each other; further apart, the blend passes through a third
    /// hue (a red into a blue goes purple).
    static let maximumBlendHueGap = 60.0

    /// A hex colour's red, green and blue as linear light, 0 to 1 each.
    private static func linearChannels(hex: String) -> [Double]? {
        let digits = hex.trimmingCharacters(in: .whitespacesAndNewlines).trimmingPrefix("#")
        guard digits.count == 6, let value = UInt32(digits, radix: 16) else { return nil }
        let encoded: [Double] = [
            Double((value >> 16) & 0xFF) / 255,
            Double((value >> 8) & 0xFF) / 255,
            Double(value & 0xFF) / 255,
        ]
        return encoded.map { channel in
            channel <= 0.04045 ? channel / 12.92 : pow((channel + 0.055) / 1.055, 2.4)
        }
    }

    /// Linear light, clipped to what sRGB can show, as two hex digits.
    private static func hexDigits(linear channel: Double) -> String {
        let clipped = min(max(channel, 0), 1)
        let encoded = clipped <= 0.0031308 ? 12.92 * clipped : 1.055 * pow(clipped, 1 / 2.4) - 0.055
        return String(format: "%02X", Int((encoded * 255).rounded()))
    }

    /// `hex` in OKLCH, or `nil` for anything that is not six hex digits.
    static func oklch(hex: String) -> OKLCH? {
        guard let rgb = linearChannels(hex: hex) else { return nil }
        let l = cbrt(0.4122214708 * rgb[0] + 0.5363325363 * rgb[1] + 0.0514459929 * rgb[2])
        let m = cbrt(0.2119034982 * rgb[0] + 0.6806995451 * rgb[1] + 0.1073969566 * rgb[2])
        let s = cbrt(0.0883024619 * rgb[0] + 0.2817188376 * rgb[1] + 0.6299787005 * rgb[2])
        let lightness = 0.2104542553 * l + 0.7936177850 * m - 0.0040720468 * s
        let a = 1.9779984951 * l - 2.4285922050 * m + 0.4505937099 * s
        let b = 0.0259040371 * l + 0.7827717662 * m - 0.8086757660 * s
        let degrees = atan2(b, a) * 180 / Double.pi
        return OKLCH(
            lightness: lightness,
            chroma: (a * a + b * b).squareRoot(),
            hue: degrees < 0 ? degrees + 360 : degrees
        )
    }

    /// `color` as six hex digits. A colour outside sRGB is clipped channel
    /// by channel, so a very light or very vivid request comes back paler
    /// than asked rather than failing; no lightness at all is black and
    /// full lightness white, whatever the chroma asked for.
    static func hex(_ color: OKLCH) -> String {
        if color.lightness <= 0 { return "000000" }
        if color.lightness >= 1 { return "FFFFFF" }
        let radians = color.hue * Double.pi / 180
        let a = color.chroma * cos(radians)
        let b = color.chroma * sin(radians)
        let l = pow(color.lightness + 0.3963377774 * a + 0.2158037573 * b, 3)
        let m = pow(color.lightness - 0.1055613458 * a - 0.0638541728 * b, 3)
        let s = pow(color.lightness - 0.0894841775 * a - 1.2914855480 * b, 3)
        let red = 4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s
        let green = -1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s
        let blue = -0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s
        return hexDigits(linear: red) + hexDigits(linear: green) + hexDigits(linear: blue)
    }

    /// `hex` with its lightness moved by `delta` (negative darkens) and its
    /// chroma scaled by `chromaScale`, hue kept. Not a colour: unchanged.
    static func shiftingLightness(_ hex: String, by delta: Double, chromaScale: Double = 1) -> String {
        guard let color = oklch(hex: hex) else { return hex }
        return self.hex(OKLCH(
            lightness: min(max(color.lightness + delta, 0), 1),
            chroma: max(color.chroma * chromaScale, 0),
            hue: color.hue
        ))
    }

    /// `hex` with its lightness held inside `range`, hue and chroma kept.
    /// A colour already inside it comes back as it was.
    static func clampingLightness(_ hex: String, to range: ClosedRange<Double>) -> String {
        guard let color = oklch(hex: hex) else { return hex }
        let lightness = min(max(color.lightness, range.lowerBound), range.upperBound)
        guard lightness != color.lightness else { return hex }
        return self.hex(OKLCH(lightness: lightness, chroma: color.chroma, hue: color.hue))
    }

    /// `hex`'s hue at `lightness`, with no more chroma than `maxChroma`:
    /// the faint tints the page fields are made of.
    static func field(_ hex: String, lightness: Double, maxChroma: Double) -> String {
        guard let color = oklch(hex: hex) else { return hex }
        return self.hex(OKLCH(
            lightness: min(max(lightness, 0), 1),
            chroma: min(color.chroma, max(maxChroma, 0)),
            hue: color.hue
        ))
    }

    /// How far apart two colours' OKLCH hues are, 0 to 180 degrees; `nil`
    /// when either is a grey (or not a colour), which has no hue.
    static func hueGap(_ first: String, _ second: String) -> Double? {
        guard let a = oklch(hex: first), let b = oklch(hex: second),
              a.chroma >= minimumHueChroma, b.chroma >= minimumHueChroma
        else { return nil }
        let gap = abs(a.hue - b.hue).truncatingRemainder(dividingBy: 360)
        return min(gap, 360 - gap)
    }

    /// Whether two colours may be blended into each other: their hues are
    /// within `maximumBlendHueGap`, or one of them is a grey. Otherwise
    /// each keeps its own place, with a neutral between them.
    static func blends(_ first: String, _ second: String) -> Bool {
        guard let gap = hueGap(first, second) else { return true }
        return gap <= maximumBlendHueGap
    }

    /// How much OKLCH lightness `fill` can gain before `ink` on it drops
    /// under `minimumInkContrast`, in steps of 0.005 up to 0.3. The Chiefs'
    /// red has almost none (0.01) under white ink, so its light comes from
    /// darkening; a navy has plenty. Ink darker than the fill only gains
    /// from a lift, so it gets the full 0.3.
    static func maxLift(fill: String, ink: String = "FFFFFF") -> Double {
        guard let color = oklch(hex: fill) else { return 0 }
        let step = 0.005
        var steps = 0
        while steps < 60 {
            let lifted = hex(OKLCH(
                lightness: min(color.lightness + Double(steps + 1) * step, 1),
                chroma: color.chroma,
                hue: color.hue
            ))
            guard let ratio = contrastRatio(ink, lifted), ratio >= minimumInkContrast else { break }
            steps += 1
        }
        return Double(steps) * step
    }

    /// `foreground` laid over `background` at `opacity`, as a hex colour:
    /// what translucent ink on a fill comes out as.
    static func compositeHex(_ foreground: String, over background: String, opacity: Double) -> String {
        mixHex(background, toward: foreground, by: opacity)
    }
}
