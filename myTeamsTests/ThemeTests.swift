//
//  ThemeTests.swift
//  myTeamsTests
//
//  Created by Stephen Rector on 10/3/26.
//  Copyright © 2026 Stephen Rector. All rights reserved.
//

import SwiftUI
import Testing

@testable import myTeams

/// The arithmetic behind the theme's accessibility primitives: scrim
/// opacity, the placeholder pulse, motion and its Reduce Motion fallbacks,
/// launch-time accessibility stand-ins and contrast-picked ink.
@Suite("Theme")
struct ThemeTests {
    @Test("Scrims keep their opacity by default")
    func scrimDefault() {
        #expect(Theme.scrimOpacity(0.5, contrast: .standard, reduceTransparency: false) == 0.5)
    }

    @Test("Increase Contrast moves a scrim a third of the way to opaque")
    func scrimIncreasedContrast() {
        let raised = Theme.scrimOpacity(0.4, contrast: .increased, reduceTransparency: false)
        #expect(abs(raised - 0.6) < 0.0001)
        #expect(Theme.scrimOpacity(1, contrast: .increased, reduceTransparency: false) == 1)
    }

    @Test("Reduce Transparency makes a scrim opaque")
    func scrimReduceTransparency() {
        #expect(Theme.scrimOpacity(0.2, contrast: .standard, reduceTransparency: true) == 1)
        #expect(Theme.scrimOpacity(0.2, contrast: .increased, reduceTransparency: true) == 1)
    }

    @Test("A gradient scrim adapts stop by stop and keeps its locations")
    func gradientScrim() {
        let stops = [
            Theme.ScrimStop(opacity: 0.6, location: 0),
            Theme.ScrimStop(opacity: 0.85, location: 1),
        ]
        #expect(Theme.scrimStops(stops, contrast: .standard, reduceTransparency: false) == stops)

        let raised = Theme.scrimStops(stops, contrast: .increased, reduceTransparency: false)
        #expect(raised.map(\.location) == [0, 1])
        #expect(abs(raised[0].opacity - (0.6 + 0.4 / 3)) < 0.0001)
        #expect(abs(raised[1].opacity - (0.85 + 0.15 / 3)) < 0.0001)

        let flat = Theme.scrimStops(stops, contrast: .standard, reduceTransparency: true)
        #expect(flat.map(\.opacity) == [1, 1])
        #expect(flat.map(\.location) == [0, 1])
    }

    @Test("Placeholders pulse between their floor and peak, and rest still under Reduce Motion")
    func placeholderPulse() {
        #expect(Theme.Placeholder.opacity(raised: false, reduceMotion: false) == Theme.Placeholder.minOpacity)
        #expect(Theme.Placeholder.opacity(raised: true, reduceMotion: false) == Theme.Placeholder.maxOpacity)
        // Still, in the pulse's own tone, whichever end it was headed for.
        let resting = Theme.Placeholder.opacity(raised: false, reduceMotion: true)
        #expect(resting == Theme.Placeholder.opacity(raised: true, reduceMotion: true))
        #expect(resting > Theme.Placeholder.minOpacity)
        #expect(resting < Theme.Placeholder.maxOpacity)
    }

    @Test("Motion plays by default and is dropped under Reduce Motion")
    func motionAnimation() {
        #expect(Theme.Motion.animation(Theme.Motion.selection, reduceMotion: false) == Theme.Motion.selection)
        #expect(Theme.Motion.animation(Theme.Motion.stateChange, reduceMotion: false) == Theme.Motion.stateChange)
        #expect(Theme.Motion.animation(Theme.Motion.selection, reduceMotion: true) == nil)
        #expect(Theme.Motion.animation(Theme.Motion.stateChange, reduceMotion: true) == nil)
    }

    @Test("Scores roll their digits, and cross-fade under Reduce Motion")
    func scoreTransition() {
        #expect(Theme.Motion.scoreTransition(value: 49, reduceMotion: false) == .numericText(value: 49))
        #expect(Theme.Motion.scoreTransition(value: 49, reduceMotion: true) == .opacity)
        #expect(Theme.Motion.scoreAnimation(reduceMotion: false) == Theme.Motion.score)
        #expect(Theme.Motion.scoreAnimation(reduceMotion: true) == Theme.Motion.reducedFade)
    }

    @Test("Launch accessibility settings are off unless a key is \"1\"")
    func launchAccessibility() {
        let none = Theme.LaunchAccessibility(environment: [:])
        #expect(!none.increaseContrast)
        #expect(!none.reduceTransparency)
        #expect(!none.reduceMotion)
        #expect(!none.lowPower)

        let all = Theme.LaunchAccessibility(environment: [
            Theme.LaunchAccessibility.increaseContrastKey: "1",
            Theme.LaunchAccessibility.reduceTransparencyKey: "1",
            Theme.LaunchAccessibility.reduceMotionKey: "1",
            Theme.LaunchAccessibility.lowPowerKey: "1",
        ])
        #expect(all.increaseContrast)
        #expect(all.reduceTransparency)
        #expect(all.reduceMotion)
        #expect(all.lowPower)

        let motionOnly = Theme.LaunchAccessibility(environment: [
            Theme.LaunchAccessibility.reduceMotionKey: "1",
            Theme.LaunchAccessibility.increaseContrastKey: "0",
        ])
        #expect(motionOnly.reduceMotion)
        #expect(!motionOnly.increaseContrast)
        #expect(!motionOnly.reduceTransparency)
        #expect(!motionOnly.lowPower)
    }

    @Test("A followed row's wash strengthens under Increase Contrast")
    func selectionWash() {
        let standard = Theme.selectionWashOpacity(contrast: .standard)
        let increased = Theme.selectionWashOpacity(contrast: .increased)
        #expect(standard == 0.15)
        #expect(increased > standard)
        #expect(increased < 0.5)
    }

    @Test("Radii nest concentrically")
    func radiiConcentric() {
        // A shape inset by the card's padding inside its card, and the
        // page's cards inset by the screen margin inside the page, keep
        // their corners concentric.
        #expect(Theme.Radius.card - Theme.Radius.inner == Theme.Layout.cardPadding)
        #expect(Theme.Radius.page - Theme.Radius.card == Theme.Layout.compactScreenMargin)
        #expect(Theme.Radius.card == 32)
        #expect(Theme.Radius.inner == 16)
        #expect(Theme.Radius.page == 48)
        #expect(Theme.Radius.small == 8)
        #expect(Theme.Radius.badge == 4)
    }

    @Test("Ink reaches 4.5:1 on any team colour", arguments: [
        "0051BA", "FFB612", "FFFFFF", "000000", "E31837", "7F7F7F", "00A3E0", "FFCD00",
    ])
    func inkContrast(background: String) throws {
        let ink = TeamColors.inkHex(on: background)
        let ratio = try #require(TeamColors.contrastRatio(ink, background))
        #expect(ratio >= TeamColors.minimumInkContrast)
    }

    @Test("Ink prefers the alternate colour only when it reads")
    func inkAlternate() {
        // Gold on navy reads; gold on white doesn't.
        #expect(TeamColors.inkHex(on: "002244", alternate: "FFB612") == "FFB612")
        #expect(TeamColors.inkHex(on: "FFFFFF", alternate: "FFB612") == "000000")
        #expect(TeamColors.inkHex(on: "0051BA", alternate: "not a colour") == "FFFFFF")
    }

    /// A team with `color` and no alternate, for the team-level ink cases.
    private func makeTeam(color: String) -> TeamRef {
        TeamRef(
            league: .nfl,
            espnID: "999",
            displayName: "Test Team",
            shortName: "Test",
            abbreviation: "TST",
            location: "Test",
            colorHex: color,
            alternateColorHex: "",
            logoURL: nil,
            logoDarkURL: nil,
            logoAsset: nil
        )
    }

    @Test("A team's ink reads on its fill, colourless teams included (B-1)", arguments: [
        ("FFE033", "000000"), ("1E3A8A", "FFFFFF"), ("", nil),
    ] as [(String, String?)])
    func teamInk(color: String, expected: String?) throws {
        let team = makeTeam(color: color)
        // What `TeamColors.ink(on:)` and `.teamInk(on:)` draw in.
        let fill = TeamColors.fillHex(for: team)
        let ink = TeamColors.inkHex(on: fill, alternate: team.alternateColorHex)
        let ratio = try #require(TeamColors.contrastRatio(ink, fill))
        #expect(ratio >= TeamColors.minimumInkContrast)
        if let expected { #expect(ink == expected) }
        #expect(TeamColors.ink(on: team) != .clear)
    }

    /// `foreground` laid over `background` at `opacity`, as a hex colour.
    private func blend(_ foreground: String, over background: String, opacity: Double) -> String {
        func channels(_ hex: String) -> [Double] {
            let value = UInt32(hex, radix: 16) ?? 0
            return [Double((value >> 16) & 0xFF), Double((value >> 8) & 0xFF), Double(value & 0xFF)]
        }
        let mixed = zip(channels(foreground), channels(background)).map { opacity * $0 + (1 - opacity) * $1 }
        return mixed.map { String(format: "%02X", Int($0.rounded())) }.joined()
    }

    @Test("A result's word reads on its own wash, light and dark, at either strength", arguments: [
        // Ink, the system colour of the wash, and the content card beneath.
        (Theme.Outcome.winLightHex, "34C759", "FFFFFF"),
        (Theme.Outcome.lossLightHex, "FF3B30", "FFFFFF"),
        (Theme.Outcome.winDarkHex, "30D158", "1C1C1E"),
        (Theme.Outcome.lossDarkHex, "FF453A", "1C1C1E"),
    ])
    func outcomeInk(ink: String, wash: String, card: String) throws {
        for contrast in [ColorSchemeContrast.standard, .increased] {
            let background = blend(wash, over: card, opacity: Theme.selectionWashOpacity(contrast: contrast))
            let ratio = try #require(TeamColors.contrastRatio(ink, background))
            #expect(ratio >= TeamColors.minimumInkContrast, "\(ink) on \(background): \(ratio)")
        }
    }

    @Test("A colourless team's fill is a fallback colour, never clear (B-1)")
    func colourlessFill() {
        let fill = TeamColors.fillHex(for: makeTeam(color: ""))
        #expect(TeamColors.fallbackFills.contains(fill))
        #expect(Color(hexString: fill) != .clear)
    }
}

/// F1 and F3: small grey text and team accents that clear WCAG on the
/// grouped surfaces they sit on.
@Suite("Readable greys and team accents")
struct AccentContrastTests {
    @Test("Small grey text clears 4.5:1 on white and on a grouped card")
    func metadataGrey() throws {
        let onWhite = try #require(TeamColors.contrastRatio(Theme.Palette.metadataLightHex, "FFFFFF"))
        let onCard = try #require(TeamColors.contrastRatio(Theme.Palette.metadataLightHex, "F2F2F7"))
        let onDark = try #require(TeamColors.contrastRatio(Theme.Palette.metadataDarkHex, "2C2C2E"))
        #expect(onWhite >= 4.5)
        #expect(onCard >= 4.5)
        #expect(onDark >= 4.5)
    }

    @Test("Every team accent clears 3:1 on the light and dark grouped surfaces",
          arguments: [
              ("E31837", "FFB81C"), ("0051BA", "E8000D"), ("004687", "BD9B60"),
              ("002A5C", "A7C6ED"), ("000000", "A5ACAF"), ("FFC72C", "00205B"),
          ])
    func accents(base: String, alternate: String) throws {
        for surface in [TeamColors.lightAccentSurfaceHex, TeamColors.darkAccentSurfaceHex] {
            let accent = TeamColors.accentHex(base, alternate: alternate, on: surface)
            let ratio = try #require(TeamColors.contrastRatio(accent, surface))
            #expect(ratio >= TeamColors.minimumAccentContrast, "\(base) on \(surface) gave \(accent)")
        }
    }

    @Test("A colour that already reads is kept; a navy takes its own light blue, a red never its gold")
    func accentChoice() {
        #expect(TeamColors.accentHex("E31837", alternate: "FFB81C", on: "FFFFFF") == "E31837")
        #expect(TeamColors.accentHex("002A5C", alternate: "A7C6ED", on: "2C2C2E") == "A7C6ED")
        #expect(TeamColors.accentHex("E31837", alternate: "FFB81C", on: "2C2C2E") != "FFB81C")
    }

    @Test("Mixing moves each channel the given share of the way")
    func mixing() {
        #expect(TeamColors.mixHex("000000", toward: "FFFFFF", by: 0.5) == "808080")
        #expect(TeamColors.mixHex("E31837", toward: "FFFFFF", by: 0) == "E31837")
        #expect(TeamColors.mixHex("E31837", toward: "FFFFFF", by: 1) == "FFFFFF")
    }
}

// MARK: - Revamp foundations

/// The largest difference in any one channel between two hex colours, 0
/// to 255: the derived colours are checked to within a rounding step or
/// two of the design's.
private func channelDistance(_ first: String, _ second: String) -> Int {
    func channels(_ hex: String) -> [Int] {
        let value = Int(hex, radix: 16) ?? 0
        return [(value >> 16) & 0xFF, (value >> 8) & 0xFF, value & 0xFF]
    }
    return zip(channels(first), channels(second)).map { abs($0 - $1) }.max() ?? 255
}

/// The WCAG contrast of two hex colours; 0, which clears no bar, for
/// anything that isn't a colour.
private func contrast(_ first: String, _ second: String) -> Double {
    TeamColors.contrastRatio(first, second) ?? 0
}

/// A hex colour's relative luminance; -1 for anything that isn't a colour.
private func luminance(_ hex: String) -> Double {
    TeamColors.relativeLuminance(hex: hex) ?? -1
}

/// The 8 pt grid, the layout it is put to, and the type ramp's fixed sizes.
@Suite("Grid, layout and type tokens")
struct LayoutTokenTests {
    @Test("The grid's steps are multiples of 8, with 4 and 2 for inside a row")
    func grid() {
        #expect(Theme.Grid.textPair == 2)
        #expect(Theme.Grid.half == 4)
        #expect(Theme.Grid.x1 == 8)
        #expect(Theme.Grid.x2 == 16)
        #expect(Theme.Grid.x3 == 24)
        #expect(Theme.Grid.x4 == 32)
        #expect(Theme.Grid.x5 == 40)
        #expect(Theme.Grid.x6 == 48)
        #expect(Theme.Grid.x8 == 64)
    }

    @Test("The screen margin is 16 at compact width and 24 at regular")
    func screenMargin() {
        #expect(Theme.Layout.screenMargin(.compact) == 16)
        #expect(Theme.Layout.screenMargin(nil) == 16)
        #expect(Theme.Layout.screenMargin(.regular) == 24)
    }

    @Test("Gaps, rows, controls and component sizes sit on the grid")
    func layout() {
        #expect(Theme.Layout.cardGap == 16)
        #expect(Theme.Layout.sectionGap == 24)
        #expect(Theme.Layout.headerToContent == 8)
        #expect(Theme.Layout.cardPadding == 16)
        #expect(Theme.Layout.groupGap == 8)
        #expect(Theme.Layout.tabBarClearance == 24)
        #expect(Theme.Layout.headerHeight == 44)
        #expect(Theme.Layout.minimumHitTarget == 44)
        #expect(Theme.Layout.Row.dense == 32)
        #expect(Theme.Layout.Row.single == 44)
        #expect(Theme.Layout.Row.double == 56)
        #expect(Theme.Layout.Row.matchup == 64)
        #expect(Theme.Layout.Row.agenda == 72)
        #expect(Theme.Layout.Control.full == 48)
        #expect(Theme.Layout.Control.prominent == 44)
        #expect(Theme.Layout.Control.pill == 32)
        #expect(Theme.Layout.Crest.xs == 16)
        #expect(Theme.Layout.Crest.s == 24)
        #expect(Theme.Layout.Crest.m == 32)
        #expect(Theme.Layout.Crest.l == 48)
        #expect(Theme.Layout.Crest.xl == 64)
        #expect(Theme.Layout.Crest.xxl == 96)
        #expect(Theme.Layout.Headshot.row == 40)
        #expect(Theme.Layout.Headshot.card == 64)
        #expect(Theme.Layout.Headshot.hero == 128)
        #expect(Theme.Layout.thumbnail == 80)
        #expect(Theme.Layout.largeThumbnail == 128)
    }

    @Test("The earlier spacing scale still answers to its names")
    func earlierSpacing() {
        #expect(Theme.Spacing.xs == Theme.Grid.half)
        #expect(Theme.Spacing.s == Theme.Grid.x1)
        #expect(Theme.Spacing.m == 12)
        #expect(Theme.Spacing.l == Theme.Grid.x2)
        #expect(Theme.Spacing.xl == 20)
    }

    @Test("The hero's figure is 56 pt, and the earlier type names are the new roles")
    func typeRoles() {
        #expect(Theme.Typography.displaySize == 56)
        #expect(Theme.Typography.regularScreenTitleSize == 40)
        #expect(Theme.Typography.regularTitleSize == 28)
        #expect(Theme.Typography.eyebrowTracking == 0.6)
        #expect(Theme.Typography.cardTitle == Theme.Typography.headline)
        #expect(Theme.Typography.statFigure == Theme.Typography.figure)
        #expect(Theme.Typography.statLabel == Theme.Typography.label)
        #expect(Theme.Typography.footnote == Theme.Typography.metadata)
    }

    @Test("A Reduce Motion cross-fade takes a fifth of a second")
    func reducedFade() {
        #expect(Theme.Motion.reducedFadeDuration == 0.2)
    }
}

/// The hero and ambient light, derived in OKLCH from a team's fill, checked
/// against the design's colours for the four seed teams.
@Suite("Ambient light")
struct AmbientLightTests {
    static let chiefs = "E31837"
    static let jayhawks = "0051BA"
    static let royals = "004687"
    static let sporting = "002A5C"

    /// Fills across the range: the seed teams, a yellow, a gold, a grey,
    /// white and black.
    static let fills = [chiefs, jayhawks, royals, sporting, "FFC72C", "FDB927", "D3BC8D", "7F7F7F", "A5ACAF", "FFFFFF", "000000", "00B140"]

    @Test("A hero's foot is its fill darkened: by 0.08 in light mode, deeper and greyer in dark", arguments: [
        ("E31837", "C6001E", "AB0021"), ("0051BA", "00389F", "003085"),
        ("004687", "002F6E", "00265A"), ("002A5C", "001445", "000C33"),
    ])
    func heroFoot(fill: String, light: String, dark: String) {
        #expect(channelDistance(Theme.Ambient.heroFoot(fill: fill, scheme: .light), light) <= 3)
        #expect(channelDistance(Theme.Ambient.heroFoot(fill: fill, scheme: .dark), dark) <= 3)
    }

    @Test("A foot the ink would not read on is the fill itself")
    func heroFootKeepsInk() throws {
        // Black on a mid grey has no room to darken.
        #expect(Theme.Ambient.heroFoot(fill: "7F7F7F", scheme: .light) == "7F7F7F")
        for fill in Self.fills {
            for scheme in [ColorScheme.light, .dark] {
                let ink = TeamColors.inkHex(on: fill)
                let foot = Theme.Ambient.heroFoot(fill: fill, scheme: scheme)
                let ratio = try #require(TeamColors.contrastRatio(ink, foot))
                #expect(ratio >= TeamColors.minimumInkContrast, "\(ink) on \(foot), the foot of \(fill)")
            }
        }
    }

    @Test("The page field is a faint tint of the team's hue", arguments: [
        ("E31837", "FFE9E7", "1C0203"), ("0051BA", "E4F1FF", "010A20"),
        ("004687", "E3F2FF", "000B1F"), ("002A5C", "E3F2FF", "000A20"),
    ])
    func pageField(fill: String, light: String, dark: String) {
        #expect(channelDistance(Theme.Ambient.pageField(fill: fill, scheme: .light), light) <= 3)
        #expect(channelDistance(Theme.Ambient.pageField(fill: fill, scheme: .dark), dark) <= 3)
    }

    @Test("The top glow is the stronger tint the page starts in", arguments: [
        ("E31837", "FFDCD9"), ("0051BA", "D4E9FF"), ("004687", "D1EBFF"), ("002A5C", "D3EAFF"),
    ])
    func topGlowLight(fill: String, light: String) {
        #expect(channelDistance(Theme.Ambient.topGlow(fill: fill, scheme: .light), light) <= 3)
    }

    @Test("The dark top glow keeps more of the team's colour")
    func topGlowDark() {
        #expect(channelDistance(Theme.Ambient.topGlow(fill: Self.chiefs, scheme: .dark), "551015") <= 3)
        #expect(channelDistance(Theme.Ambient.topGlow(fill: Self.jayhawks, scheme: .dark), "092B5F") <= 3)
    }

    @Test("The page starts in the top glow in light mode and the page field in dark")
    func pageTop() {
        for fill in Self.fills {
            #expect(Theme.Ambient.pageTop(fill: fill, scheme: .light) == Theme.Ambient.topGlow(fill: fill, scheme: .light))
            #expect(Theme.Ambient.pageTop(fill: fill, scheme: .dark) == Theme.Ambient.pageField(fill: fill, scheme: .dark))
        }
    }

    @Test("Small grey text reads on every seed team's page field")
    func metadataOnPageField() throws {
        for fill in [Self.chiefs, Self.jayhawks, Self.royals, Self.sporting] {
            let light = Theme.Ambient.pageField(fill: fill, scheme: .light)
            let dark = Theme.Ambient.pageField(fill: fill, scheme: .dark)
            // 4.50 to 4.58 in light mode: at the bar, within the rounding of a hex channel.
            #expect(contrast(Theme.Palette.metadataLightHex, light) >= 4.49)
            #expect(contrast(Theme.Palette.metadataDarkHex, dark) >= 4.5)
        }
    }

    @Test("Increase Contrast pales the fields, and they keep the team's hue out of the ground")
    func fieldsUnderIncreasedContrast() throws {
        for fill in [Self.chiefs, Self.jayhawks, Self.royals, Self.sporting] {
            let full = try #require(TeamColors.oklch(hex: Theme.Ambient.pageField(fill: fill, scheme: .light)))
            let half = try #require(TeamColors.oklch(hex: Theme.Ambient.pageField(fill: fill, scheme: .light, intensity: 0.5)))
            #expect(half.lightness > full.lightness)
            #expect(half.chroma < full.chroma)
            let glow = try #require(TeamColors.oklch(hex: Theme.Ambient.topGlow(fill: fill, scheme: .light, intensity: 0.5)))
            #expect(glow.chroma < 0.03)
        }
    }

    @Test("Dark-mode team tiles share one lightness band", arguments: [
        ("E31837", "C4001C"), ("004687", "135395"), ("002A5C", "2A5389"), ("0051BA", "0051BA"),
    ])
    func darkTileBand(fill: String, expected: String) throws {
        let tile = Theme.Ambient.tileFill(fill: fill, scheme: .dark)
        #expect(channelDistance(tile, expected) <= 3)
        // Within the band, give or take what clipping a vivid red to sRGB costs.
        let lightness = try #require(TeamColors.oklch(hex: tile)).lightness
        #expect(lightness > Theme.Ambient.darkTileBand.lowerBound - 0.02)
        #expect(lightness < Theme.Ambient.darkTileBand.upperBound + 0.02)
        // Light mode is the team's colour, untouched.
        #expect(Theme.Ambient.tileFill(fill: fill, scheme: .light) == fill)
    }

    @Test("A tile's ink reads on its fill and its foot, in either scheme")
    func tilePalette() throws {
        for fill in Self.fills {
            for scheme in [ColorScheme.light, .dark] {
                let tile = Theme.TilePalette(fillHex: fill, scheme: scheme)
                #expect(contrast(tile.inkHex, tile.fillHex) >= 4.5, "\(fill) \(scheme)")
                #expect(contrast(tile.inkHex, tile.footHex) >= 4.5, "\(fill) \(scheme)")
                #expect(Theme.TilePalette(fillHex: fill, scheme: scheme, intensity: 0.5).footHex == tile.fillHex)
            }
        }
        #expect(Theme.TilePalette(fillHex: Self.sporting, scheme: .dark).inkHex == "FFFFFF")
    }

    @Test("Glass over a team colour is tinted with the fill a quarter of the way to black", arguments: [
        ("E31837", "AA1229"), ("0051BA", "003D8C"), ("004687", "003465"), ("002A5C", "002045"),
    ])
    func chipTint(fill: String, expected: String) throws {
        let tint = Theme.Ambient.chipTint(fill: fill)
        #expect(channelDistance(tint, expected) <= 3)
        // White on the tint, where a white wash on the fill would not read.
        #expect(contrast("FFFFFF", tint) >= 4.5)
    }

    @Test("A hero's button is its ink, lettered in the team colour at 4.5:1")
    func heroButton() throws {
        #expect(Theme.Ambient.buttonFill(fill: Self.chiefs) == "FFFFFF")
        #expect(channelDistance(Theme.Ambient.buttonLabel(fill: Self.chiefs), "C4001C") <= 3)
        #expect(Theme.Ambient.buttonLabel(fill: Self.sporting) == Self.sporting)
        for fill in Self.fills {
            let button = Theme.Ambient.buttonFill(fill: fill)
            let label = Theme.Ambient.buttonLabel(fill: fill)
            #expect(contrast(label, button) >= 4.5, "\(label) on \(button) for \(fill)")
        }
    }

    @Test("Secondary hero ink is 0.85, raised to full on the Chiefs' red")
    func heroSecondaryOpacity() {
        #expect(Theme.heroSecondaryOpacity(fill: Self.chiefs) == 1)
        #expect(Theme.heroSecondaryOpacity(fill: Self.jayhawks) == 0.85)
        #expect(Theme.heroSecondaryOpacity(fill: Self.royals) == 0.85)
        #expect(Theme.heroSecondaryOpacity(fill: Self.sporting) == 0.85)
        // The darkened chip fill and the Chiefs' foot have the room.
        #expect(Theme.heroSecondaryOpacity(fill: "AA1229") == 0.85)
        #expect(Theme.heroSecondaryOpacity(fill: "C6001E") == 0.85)
    }

    @Test("Secondary hero ink reads at 4.5:1 on any fill")
    func heroSecondaryInkReads() throws {
        for fill in Self.fills + ["D92B3A", "E85A10", "168FE0", "7C7E8C"] {
            let ink = TeamColors.inkHex(on: fill)
            let opacity = Theme.heroSecondaryOpacity(fill: fill)
            #expect(opacity >= 0.85)
            #expect(opacity <= 1)
            let composite = TeamColors.compositeHex(ink, over: fill, opacity: opacity)
            #expect(contrast(composite, fill) >= 4.5, "\(fill) at \(opacity)")
        }
    }

    @Test("A hero's palette keeps every text colour legible, in either scheme")
    func heroPaletteLegible() throws {
        for fill in Self.fills {
            for scheme in [ColorScheme.light, .dark] {
                let palette = Theme.HeroPalette(fillHex: fill, opponentHex: Self.sporting, scheme: scheme)
                let note = "\(fill) \(scheme)"
                for stop in [palette.fillHex, palette.footHex] {
                    #expect(contrast(palette.inkHex, stop) >= 4.5, "\(note): ink on \(stop)")
                    let secondary = TeamColors.compositeHex(palette.inkHex, over: stop, opacity: palette.secondaryOpacity)
                    #expect(contrast(secondary, stop) >= 4.5, "\(note): secondary ink on \(stop)")
                }
                #expect(contrast(palette.chipInkHex, palette.chipTintHex) >= 4.5, "\(note): chip")
                #expect(contrast(palette.chipInkHex, palette.chipSelectedHex) >= 4.5, "\(note): selected chip")
                #expect(palette.chipSelectedHex != palette.chipTintHex, "\(note): the selected chip stands out")
                #expect(contrast(palette.buttonLabelHex, palette.buttonHex) >= 4.5, "\(note): button")
                if let glow = palette.opponentGlowHex {
                    #expect(contrast(palette.inkHex, glow) >= 4.5, "\(note): ink on the glow")
                }
                #expect(palette.pageTopHex == Theme.Ambient.pageTop(fill: fill, scheme: scheme))
                #expect(palette.isDark == (scheme == .dark))
                #expect(!palette.isFlat)
            }
        }
    }

    @Test("The seed teams' heroes are the design's colours")
    func heroPaletteSeedTeams() {
        let light = Theme.HeroPalette(fillHex: Self.chiefs, opponentHex: Self.sporting, scheme: .light)
        #expect(light.fillHex == Self.chiefs)
        #expect(channelDistance(light.footHex, "C6001E") <= 3)
        #expect(channelDistance(light.pageTopHex, "FFDCD9") <= 3)
        #expect(light.inkHex == "FFFFFF")
        #expect(light.secondaryOpacity == 1)
        #expect(channelDistance(light.chipTintHex, "AA1229") <= 3)
        #expect(light.buttonHex == "FFFFFF")
        #expect(channelDistance(light.buttonLabelHex, "C4001C") <= 3)
        #expect(light.opponentGlowHex == Self.sporting)
        #expect(light.opponentGlowStrength == 1)
        #expect(light.barScheme == .dark)

        let dark = Theme.HeroPalette(fillHex: Self.chiefs, scheme: .dark)
        #expect(dark.fillHex == Self.chiefs)
        #expect(channelDistance(dark.footHex, "AB0021") <= 3)
        #expect(channelDistance(dark.pageTopHex, "1C0203") <= 3)
        #expect(dark.opponentGlowHex == nil)

        #expect(Theme.HeroPalette(fillHex: Self.sporting, scheme: .light).secondaryOpacity == 0.85)
    }

    @Test("A light fill's hero takes black ink in light mode and is deepened under white ink in dark")
    func heroPaletteLightFill() throws {
        let light = Theme.HeroPalette(fillHex: "FFC72C", opponentHex: Self.sporting, scheme: .light)
        #expect(light.fillHex == "FFC72C")
        #expect(light.inkHex == "000000")
        #expect(light.buttonHex == "000000")
        #expect(light.barScheme == .light)
        // No glow under dark ink: its veil would take the text with it.
        #expect(light.opponentGlowHex == nil)

        let dark = Theme.HeroPalette(fillHex: "FFC72C", opponentHex: Self.sporting, scheme: .dark)
        #expect(dark.teamFillHex == "FFC72C")
        #expect(dark.fillHex != "FFC72C")
        #expect(dark.inkHex == "FFFFFF")
        #expect(dark.opponentGlowHex != nil)
        let lightness = try #require(TeamColors.oklch(hex: dark.fillHex)).lightness
        #expect(lightness <= 0.52)
    }

    @Test("Under Reduce Transparency or Increase Contrast the hero is one flat fill")
    func heroPaletteFlat() {
        for scheme in [ColorScheme.light, .dark] {
            let half = Theme.HeroPalette(fillHex: Self.chiefs, opponentHex: Self.sporting, scheme: scheme, intensity: 0.5)
            #expect(half.isFlat)
            #expect(half.footHex == half.fillHex)
            #expect(half.opponentGlowHex == nil)
            #expect(half.opponentGlowStrength == 0)

            let none = Theme.HeroPalette(fillHex: Self.chiefs, scheme: scheme, intensity: 0)
            #expect(none.isFlat)
            #expect(none.pageTopHex == Theme.Ambient.groundHex(scheme: scheme))
        }
    }

    @Test("A hero with no colour to take falls back to the neutral fill")
    func heroPaletteColourless() {
        let palette = Theme.HeroPalette(fillHex: "", scheme: .light)
        #expect(palette.fillHex == Theme.HeroPalette.neutralFillHex)
        #expect(palette.inkHex == "FFFFFF")
        #expect(Theme.TilePalette(fillHex: "not a colour", scheme: .light).fillHex == Theme.HeroPalette.neutralFillHex)
    }

    @Test("An opponent's glow is full for a calm colour and toned down for a vivid one")
    func opponentGlowStrength() {
        #expect(Theme.Ambient.opponentGlowStrength(opponent: Self.sporting) == 1)
        #expect(Theme.Ambient.opponentGlowStrength(opponent: "00B140") == Theme.Ambient.vividGlowStrength)
        #expect(Theme.Ambient.opponentGlowStrength(opponent: Self.chiefs) == Theme.Ambient.vividGlowStrength)
        let royals = Theme.Ambient.opponentGlowStrength(opponent: Self.royals)
        #expect(royals > Theme.Ambient.vividGlowStrength)
        #expect(royals <= 1)
        #expect(Theme.Ambient.opponentGlowStrength(opponent: "not a colour") == 0)
        #expect(Theme.Ambient.opponentGlowScale(strength: 1) == 1)
        #expect(Theme.Ambient.opponentGlowScale(strength: Theme.Ambient.vividGlowStrength) == 0.75)
        #expect(Theme.Ambient.opponentGlowScale(strength: 0) == 0.75)
    }

    @Test("An opponent's glow is darkened until white ink reads on it, and there is none under dark ink")
    func opponentGlow() throws {
        #expect(Theme.Ambient.opponentGlow(opponent: Self.sporting) == Self.sporting)
        for opponent in ["00B140", "D3BC8D", "FFC72C", "FFFFFF", "69BE28", "0080C6"] {
            let glow = try #require(Theme.Ambient.opponentGlow(opponent: opponent))
            #expect(contrast("FFFFFF", glow) >= 4.5, "\(opponent) glows \(glow)")
        }
        #expect(Theme.Ambient.opponentGlow(opponent: Self.sporting, ink: "000000") == nil)
        #expect(Theme.Ambient.opponentGlow(opponent: "") == nil)
    }

    @Test("The brand theme's field is fainter than a team's")
    func themeField() throws {
        for scheme in [ColorScheme.light, .dark] {
            let theme = try #require(TeamColors.oklch(hex: Theme.Ambient.themeField(accent: Self.jayhawks, scheme: scheme)))
            let team = try #require(TeamColors.oklch(hex: Theme.Ambient.topGlow(fill: Self.jayhawks, scheme: scheme)))
            #expect(theme.chroma < team.chroma)
        }
        #expect(Theme.Ambient.themeFieldDepth < Theme.Ambient.fieldDepth)
        #expect(Theme.Ambient.glowDepth < Theme.Ambient.fieldDepth)
    }

    @Test("Ambient light is off under Reduce Transparency, halved under Increase Contrast, and never dimmed by motion settings")
    func ambientIntensity() {
        #expect(Theme.ambientIntensity(contrast: .standard, reduceTransparency: false, reduceMotion: false, lowPower: false) == 1)
        #expect(Theme.ambientIntensity(contrast: .increased, reduceTransparency: false, reduceMotion: false, lowPower: false) == 0.5)
        #expect(Theme.ambientIntensity(contrast: .standard, reduceTransparency: true, reduceMotion: false, lowPower: false) == 0)
        #expect(Theme.ambientIntensity(contrast: .increased, reduceTransparency: true, reduceMotion: true, lowPower: true) == 0)
        #expect(Theme.ambientIntensity(contrast: .standard, reduceTransparency: false, reduceMotion: true, lowPower: false) == 1)
        #expect(Theme.ambientIntensity(contrast: .standard, reduceTransparency: false, reduceMotion: false, lowPower: true) == 1)
    }

    @Test("Ambient light holds still under Reduce Motion, Low Power Mode and Reduce Transparency")
    func ambientMoves() {
        #expect(Theme.ambientMoves(reduceTransparency: false, reduceMotion: false, lowPower: false))
        #expect(!Theme.ambientMoves(reduceTransparency: true, reduceMotion: false, lowPower: false))
        #expect(!Theme.ambientMoves(reduceTransparency: false, reduceMotion: true, lowPower: false))
        #expect(!Theme.ambientMoves(reduceTransparency: false, reduceMotion: false, lowPower: true))
    }

    @Test("Custom chrome gains a full-strength rim under Increase Contrast only")
    func chromeStroke() {
        #expect(Theme.chromeStrokeOpacity(contrast: .standard) == 0)
        #expect(Theme.chromeStrokeOpacity(contrast: .increased) == 1)
    }

    @Test("A hero's collapse runs from 0 to 1 over its height less the bar's")
    func heroCollapse() {
        #expect(Theme.heroCollapseProgress(offset: 0, heroHeight: 400, barHeight: 100) == 0)
        #expect(Theme.heroCollapseProgress(offset: 150, heroHeight: 400, barHeight: 100) == 0.5)
        #expect(Theme.heroCollapseProgress(offset: 300, heroHeight: 400, barHeight: 100) == 1)
        // Clamped: a pull, and a scroll past the hero.
        #expect(Theme.heroCollapseProgress(offset: -80, heroHeight: 400, barHeight: 100) == 0)
        #expect(Theme.heroCollapseProgress(offset: 900, heroHeight: 400, barHeight: 100) == 1)
        // A hero no taller than its bar, as before it is measured.
        #expect(Theme.heroCollapseProgress(offset: 0, heroHeight: 0, barHeight: 100) == 0)
        #expect(Theme.heroCollapseProgress(offset: 10, heroHeight: 100, barHeight: 100) == 1)
    }

    @Test("The compact title fades in over the last quarter, or switches at nine tenths under Reduce Motion")
    func heroCompactTitle() {
        #expect(Theme.heroCompactOpacity(progress: 0, reduceMotion: false) == 0)
        #expect(Theme.heroCompactOpacity(progress: 0.75, reduceMotion: false) == 0)
        #expect(Theme.heroCompactOpacity(progress: 0.875, reduceMotion: false) == 0.5)
        #expect(Theme.heroCompactOpacity(progress: 1, reduceMotion: false) == 1)
        #expect(Theme.heroCompactOpacity(progress: 0.89, reduceMotion: true) == 0)
        #expect(Theme.heroCompactOpacity(progress: 0.9, reduceMotion: true) == 1)
        #expect(Theme.heroCompactOpacity(progress: 1, reduceMotion: true) == 1)
    }
}

/// The link colour: the brand accent clamped until it reads on what it
/// sits on.
@Suite("Link colour")
struct LinkColourTests {
    @Test("Classic's links are the brand blue, paler on the dark inset")
    func classic() {
        let classic = Theme.Palette.LinkAccent.classic
        #expect(Theme.Palette.linkHex(accent: classic, scheme: .light) == "0051BA")
        #expect(Theme.Palette.linkHex(accent: classic, scheme: .light, surface: .inset) == "0051BA")
        #expect(Theme.Palette.linkHex(accent: classic, scheme: .dark) == "4C8DF6")
        #expect(Theme.Palette.linkHex(accent: classic, scheme: .dark, surface: .inset) == "7FB0FF")
        // Increase Contrast takes the asset's own high-contrast accent.
        #expect(Theme.Palette.linkHex(accent: classic, scheme: .light, contrast: .increased) == "003D8F")
        #expect(Theme.Palette.linkHex(accent: classic, scheme: .dark, contrast: .increased) == "7FB0FF")
    }

    @Test("Classic's link reads on white, the grouped page, every seed team's tinted page and the dark surfaces")
    func classicOnSurfaces() throws {
        let light = Theme.Palette.linkHex(accent: .classic, scheme: .light)
        let dark = Theme.Palette.linkHex(accent: .classic, scheme: .dark)
        var lightSurfaces = ["FFFFFF", "F2F2F7"]
        var darkSurfaces = ["000000", "1C1C1E"]
        for fill in ["E31837", "0051BA", "004687", "002A5C"] {
            lightSurfaces.append(Theme.Ambient.pageField(fill: fill, scheme: .light))
            lightSurfaces.append(Theme.Ambient.topGlow(fill: fill, scheme: .light))
            darkSurfaces.append(Theme.Ambient.pageField(fill: fill, scheme: .dark))
        }
        for surface in lightSurfaces {
            #expect(contrast(light, surface) >= 4.5, "\(light) on \(surface)")
        }
        for surface in darkSurfaces {
            #expect(contrast(dark, surface) >= 4.5, "\(dark) on \(surface)")
        }
        let inset = Theme.Palette.linkHex(accent: .classic, scheme: .dark, surface: .inset)
        #expect(contrast(inset, "2C2C2E") >= 4.5)
    }

    @Test("The strongest light tint a link must clear is no lighter than any hue's top glow")
    func lightTintFloor() throws {
        let floor = try #require(TeamColors.relativeLuminance(hex: Theme.Palette.lightTintFloorHex))
        for hue in stride(from: 0.0, to: 360.0, by: 15.0) {
            let glow = TeamColors.hex(TeamColors.OKLCH(lightness: 0.93, chroma: 0.05, hue: hue))
            let glowLuminance = try #require(TeamColors.relativeLuminance(hex: glow))
            #expect(glowLuminance >= floor - 0.005, "hue \(hue): \(glow)")
        }
    }

    @Test("An accent that fails is moved towards black in light mode and white in dark, no further than it must")
    func clamps() throws {
        // A pale sky blue on white, and a deep navy on a dark card.
        let accent = Theme.Palette.LinkAccent(lightHex: "#8AC7F0", darkHex: "002A5C")
        #expect(accent.lightHex == "8AC7F0")
        let light = Theme.Palette.linkHex(accent: accent, scheme: .light)
        #expect(light != "8AC7F0")
        #expect(luminance(light) < luminance("8AC7F0"))
        for surface in Theme.Palette.linkSurfaceHexes(scheme: .light, surface: .page) {
            #expect(contrast(light, surface) >= 4.5)
        }
        // Close to the bar, not all the way to black.
        #expect(contrast(light, Theme.Palette.lightTintFloorHex) < 5.5)

        let dark = Theme.Palette.linkHex(accent: accent, scheme: .dark)
        #expect(luminance(dark) > luminance("002A5C"))
        for surface in Theme.Palette.linkSurfaceHexes(scheme: .dark, surface: .page) {
            #expect(contrast(dark, surface) >= 4.5)
        }
    }
}
