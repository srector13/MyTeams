//
//  TeamLogoTests.swift
//  myTeamsTests
//
//  Created by Stephen Rector on 9/27/26.
//  Copyright © 2026 Stephen Rector. All rights reserved.
//

import Foundation
import Testing

@testable import myTeams

/// The colour arithmetic behind the monogram badge and the header crest's
/// variant.
@Suite("Team logo colours")
struct TeamLogoTests {
    private func team(
        color: String,
        alternate: String,
        abbreviation: String = "TST",
        dark: Bool = false,
        league: LeagueID = .nfl
    ) -> TeamRef {
        TeamRef(
            league: league,
            espnID: "999",
            displayName: "Test Team",
            shortName: "Test",
            abbreviation: abbreviation,
            location: "Test",
            colorHex: color,
            alternateColorHex: alternate,
            logoURL: URL(string: "https://a.espncdn.com/i/teamlogos/nfl/500/tst.png"),
            logoDarkURL: dark ? URL(string: "https://a.espncdn.com/i/teamlogos/nfl/500-dark/tst.png") : nil,
            logoAsset: nil
        )
    }

    @Test("Relative luminance runs from black to white, per WCAG 2")
    func luminance() throws {
        #expect(TeamColors.relativeLuminance(hex: "000000") == 0)
        #expect(TeamColors.relativeLuminance(hex: "FFFFFF") == 1)
        #expect(TeamColors.relativeLuminance(hex: "#ffffff") == 1)
        // Pure green outweighs pure red, which outweighs pure blue.
        let red = try #require(TeamColors.relativeLuminance(hex: "FF0000"))
        let green = try #require(TeamColors.relativeLuminance(hex: "00FF00"))
        let blue = try #require(TeamColors.relativeLuminance(hex: "0000FF"))
        #expect(abs(red - 0.2126) < 0.0001)
        #expect(abs(green - 0.7152) < 0.0001)
        #expect(abs(blue - 0.0722) < 0.0001)
        #expect(TeamColors.relativeLuminance(hex: "") == nil)
        #expect(TeamColors.relativeLuminance(hex: "12345") == nil)
        #expect(TeamColors.relativeLuminance(hex: "GGGGGG") == nil)
    }

    @Test("Contrast ratios: 21:1 for black on white, 1:1 for a colour on itself")
    func contrast() throws {
        let ratio = try #require(TeamColors.contrastRatio("000000", "FFFFFF"))
        #expect(abs(ratio - 21) < 0.0001)
        #expect(TeamColors.contrastRatio("E31837", "E31837") == 1)
        #expect(TeamColors.contrastRatio("", "FFFFFF") == nil)
    }

    @Test("The badge text takes the alternate colour when it stands out")
    func textColour() {
        // Sporting navy with light blue: 8.0:1, so the light blue.
        #expect(TeamColors.monogramTextHex(for: team(color: "002A5C", alternate: "A7C6ED")) == "A7C6ED")
        // Chiefs red with gold is only 2.7:1; white (4.7:1) beats black (4.5:1).
        #expect(TeamColors.monogramTextHex(for: team(color: "e31837", alternate: "ffb612")) == "FFFFFF")
        // Navy with a near-navy alternate: too close, so white.
        #expect(TeamColors.monogramTextHex(for: team(color: "002A5C", alternate: "0B1C3A")) == "FFFFFF")
        // Yellow with no alternate: black reads better than white.
        #expect(TeamColors.monogramTextHex(for: team(color: "FFD700", alternate: "")) == "000000")
    }

    @Test("A colourless team gets a stable, dark fallback fill")
    func fallbackFill() {
        let colourless = team(color: "", alternate: "")
        let fill = TeamColors.fillHex(for: colourless)
        #expect(TeamColors.fallbackFills.contains(fill))
        #expect(TeamColors.fillHex(for: colourless) == fill)  // deterministic
        #expect(TeamColors.monogramTextHex(for: colourless) == "FFFFFF")
        #expect(TeamColors.fillHex(for: team(color: "0051BA", alternate: "")) == "0051BA")
        // FNV-1a's published test vector.
        #expect(TeamColors.stableHash("a") == 0xaf63_dc4c_8601_ec8c)
    }

    @Test("Teams with no abbreviation are badged with their sport's symbol")
    func symbols() {
        #expect(TeamColors.symbolName(for: .football) == "football.fill")
        #expect(TeamColors.symbolName(for: .basketball) == "basketball.fill")
        #expect(TeamColors.symbolName(for: .baseball) == "baseball.fill")
        #expect(TeamColors.symbolName(for: .soccer) == "soccerball")
        #expect(TeamColors.symbolName(for: .hockey) == "hockey.puck.fill")
        #expect(LeagueID(sport: "hockey", league: "nhl").descriptor.kind == .hockey)
    }

    @Test("The header crest goes dark on a dark background, if the team has a dark crest")
    func headerVariant() {
        #expect(TeamColors.logoVariant(for: team(color: "002A5C", alternate: "", dark: true), onBackground: "002A5C") == .dark)
        #expect(TeamColors.logoVariant(for: team(color: "002A5C", alternate: "", dark: false), onBackground: "002A5C") == .default)
        #expect(TeamColors.logoVariant(for: team(color: "FFD700", alternate: "", dark: true), onBackground: "FFD700") == .default)
        #expect(TeamColors.logoVariant(for: team(color: "", alternate: "", dark: true), onBackground: "") == .default)
    }
}

// MARK: - OKLCH

/// The perceptual colour arithmetic the hero and ambient light are derived
/// with: conversion both ways, and the lightness and chroma moves.
@Suite("OKLCH colour arithmetic")
struct OKLCHTests {
    @Test("Black, white and a grey have no chroma; lightness runs 0 to 1")
    func neutrals() throws {
        let black = try #require(TeamColors.oklch(hex: "000000"))
        let white = try #require(TeamColors.oklch(hex: "FFFFFF"))
        let grey = try #require(TeamColors.oklch(hex: "#808080"))
        #expect(abs(black.lightness) < 0.001)
        #expect(abs(white.lightness - 1) < 0.001)
        #expect(black.chroma < 0.001)
        #expect(white.chroma < 0.001)
        #expect(grey.chroma < 0.001)
        #expect(grey.lightness > 0.55)
        #expect(grey.lightness < 0.65)
        #expect(TeamColors.oklch(hex: "") == nil)
        #expect(TeamColors.oklch(hex: "12345") == nil)
        #expect(TeamColors.oklch(hex: "GGGGGG") == nil)
    }

    @Test("The seed teams' colours in OKLCH", arguments: [
        ("E31837", 0.585, 0.226, 22.0), ("0051BA", 0.462, 0.179, 259.0),
        ("004687", 0.396, 0.125, 254.0), ("002A5C", 0.292, 0.100, 256.0),
    ])
    func seedTeams(hex: String, lightness: Double, chroma: Double, hue: Double) throws {
        let color = try #require(TeamColors.oklch(hex: hex))
        #expect(abs(color.lightness - lightness) < 0.002)
        #expect(abs(color.chroma - chroma) < 0.002)
        #expect(abs(color.hue - hue) < 1)
    }

    @Test("A colour survives the trip to OKLCH and back", arguments: [
        "E31837", "0051BA", "004687", "002A5C", "FFC72C", "00B140", "000000", "FFFFFF", "7F7F7F", "A7C6ED",
    ])
    func roundTrip(hex: String) throws {
        let color = try #require(TeamColors.oklch(hex: hex))
        #expect(TeamColors.hex(color) == hex)
    }

    @Test("A colour outside sRGB is clipped, not refused")
    func clipping() {
        #expect(TeamColors.hex(TeamColors.OKLCH(lightness: 1.4, chroma: 0, hue: 0)) == "FFFFFF")
        #expect(TeamColors.hex(TeamColors.OKLCH(lightness: -0.2, chroma: 0, hue: 0)) == "000000")
        #expect(TeamColors.hex(TeamColors.OKLCH(lightness: 0.6, chroma: 0.9, hue: 30)).count == 6)
    }

    @Test("Shifting lightness darkens or lifts and keeps the hue")
    func shifting() throws {
        let base = try #require(TeamColors.oklch(hex: "0051BA"))
        let darker = try #require(TeamColors.oklch(hex: TeamColors.shiftingLightness("0051BA", by: -0.08)))
        let lighter = try #require(TeamColors.oklch(hex: TeamColors.shiftingLightness("0051BA", by: 0.08)))
        #expect(abs(darker.lightness - (base.lightness - 0.08)) < 0.01)
        #expect(abs(lighter.lightness - (base.lightness + 0.08)) < 0.01)
        #expect(abs(darker.hue - base.hue) < 3)
        #expect(TeamColors.shiftingLightness("0051BA", by: 0) == "0051BA")
        #expect(TeamColors.shiftingLightness("0051BA", by: -2) == "000000")
        let greyer = try #require(TeamColors.oklch(hex: TeamColors.shiftingLightness("E31837", by: -0.12, chromaScale: 0.85)))
        #expect(greyer.chroma < 0.226)
        #expect(TeamColors.shiftingLightness("not a colour", by: -0.08) == "not a colour")
    }

    @Test("Clamping lightness leaves a colour inside the range alone")
    func clamping() throws {
        #expect(TeamColors.clampingLightness("0051BA", to: 0.44...0.50) == "0051BA")
        let lifted = try #require(TeamColors.oklch(hex: TeamColors.clampingLightness("002A5C", to: 0.44...0.50)))
        #expect(abs(lifted.lightness - 0.44) < 0.01)
        // A vivid red at that lightness is outside sRGB; clipping it costs a little.
        let lowered = try #require(TeamColors.oklch(hex: TeamColors.clampingLightness("E31837", to: 0.44...0.50)))
        #expect(abs(lowered.lightness - 0.50) < 0.02)
        #expect(TeamColors.clampingLightness("", to: 0...1) == "")
    }

    @Test("A field takes the hue, sets the lightness and caps the chroma")
    func field() throws {
        let tint = try #require(TeamColors.oklch(hex: TeamColors.field("E31837", lightness: 0.955, maxChroma: 0.03)))
        #expect(abs(tint.lightness - 0.955) < 0.01)
        #expect(tint.chroma <= 0.035)
        #expect(abs(tint.hue - 22) < 6)
        // A colour with less chroma than the cap keeps its own.
        let grey = try #require(TeamColors.oklch(hex: TeamColors.field("7C7E8C", lightness: 0.95, maxChroma: 0.04)))
        #expect(grey.chroma < 0.03)
        #expect(TeamColors.field("E31837", lightness: 0.955, maxChroma: 0) == TeamColors.field("0051BA", lightness: 0.955, maxChroma: 0))
    }

    @Test("Hue gaps: a red and a blue are far apart, a navy and its light blue close, a grey has none")
    func hueGaps() throws {
        let redBlue = try #require(TeamColors.hueGap("E31837", "0051BA"))
        #expect(abs(redBlue - 123) < 2)
        #expect(!TeamColors.blends("E31837", "0051BA"))
        #expect(!TeamColors.blends("E31837", "0080C6"))
        #expect(!TeamColors.blends("0051BA", "E8000D"))
        let royals = try #require(TeamColors.hueGap("004687", "7AB2DD"))
        #expect(royals < 15)
        #expect(TeamColors.blends("004687", "7AB2DD"))
        #expect(TeamColors.blends("002A5C", "A7C6ED"))
        #expect(TeamColors.hueGap("808080", "E31837") == nil)
        #expect(TeamColors.hueGap("", "E31837") == nil)
        // Nothing to go muddy with a grey.
        #expect(TeamColors.blends("808080", "E31837"))
        // The gap is the short way round the wheel.
        let wrapped = try #require(TeamColors.hueGap("E31837", "E3187F"))
        #expect(wrapped <= 180)
    }

    @Test("How far a fill can lighten under white ink", arguments: [
        ("E31837", 0.01), ("0051BA", 0.11), ("004687", 0.17), ("002A5C", 0.275),
    ])
    func maxLift(fill: String, expected: Double) throws {
        let lift = TeamColors.maxLift(fill: fill)
        #expect(abs(lift - expected) < 0.0051)
        // At the lift the ink still reads.
        let lifted = TeamColors.shiftingLightness(fill, by: lift)
        #expect((TeamColors.contrastRatio("FFFFFF", lifted) ?? 0) >= 4.45)
    }

    @Test("Dark ink only gains from a lift, and a fill that isn't a colour has none")
    func maxLiftEdges() {
        #expect(abs(TeamColors.maxLift(fill: "FFC72C", ink: "000000") - 0.3) < 0.0001)
        #expect(TeamColors.maxLift(fill: "") == 0)
        #expect(TeamColors.maxLift(fill: "FFFFFF") == 0)
    }

    @Test("Compositing lays one colour over another at an opacity")
    func compositing() {
        #expect(TeamColors.compositeHex("FFFFFF", over: "000000", opacity: 0.5) == "808080")
        #expect(TeamColors.compositeHex("FFFFFF", over: "E31837", opacity: 1) == "FFFFFF")
        #expect(TeamColors.compositeHex("FFFFFF", over: "E31837", opacity: 0) == "E31837")
    }
}
