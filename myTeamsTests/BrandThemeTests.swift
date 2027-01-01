//
//  BrandThemeTests.swift
//  myTeamsTests
//
//  Created by Stephen Rector on 10/10/26.
//  Copyright © 2026 Stephen Rector. All rights reserved.
//

import Foundation
import SwiftUI
import Testing
import UIKit

@testable import myTeams

/// The brand themes (`BrandTheme`): the designer's palettes, their storage,
/// their art, the alternate app icons they switch to, and the first-launch
/// step that offers them (`ThemeOnboarding`).
@Suite("Brand theme")
struct BrandThemeTests {
    /// The designer's `palettes.json`, by id: iconLight background, lanes,
    /// tee; iconDark background, lanes, tee; logoOnLight lanes, tee;
    /// logoOnDark lanes, tee; appIconName.
    static let expected: [String: [String]] = [
        "cobalt": ["#2443F2", "#92A1F8", "#FFFFFF", "#0E1016", "#5673FF", "#FFFFFF", "#2443F2", "#0E1016", "#5673FF", "#FFFFFF", "AppIcon-Cobalt"],
        "sky": ["#168FE0", "#8AC7F0", "#FFFFFF", "#0E1016", "#5CC0FF", "#FFFFFF", "#168FE0", "#0E1016", "#5CC0FF", "#FFFFFF", "AppIcon-Sky"],
        "teal": ["#0E8F84", "#86C7C2", "#FFFFFF", "#0E1016", "#2DD4BF", "#FFFFFF", "#0E8F84", "#0E1016", "#2DD4BF", "#FFFFFF", "AppIcon-Teal"],
        "green": ["#15964A", "#8ACAA4", "#FFFFFF", "#0E1016", "#3DDC84", "#FFFFFF", "#15964A", "#0E1016", "#3DDC84", "#FFFFFF", "AppIcon-Green"],
        "gold": ["#F5B81F", "#FADC8F", "#0E1016", "#0E1016", "#FFC83D", "#FFFFFF", "#B97A00", "#0E1016", "#FFC83D", "#FFFFFF", "AppIcon-Gold"],
        "orange": ["#E85A10", "#F4AC88", "#FFFFFF", "#0E1016", "#FF8A3D", "#FFFFFF", "#E85A10", "#0E1016", "#FF8A3D", "#FFFFFF", "AppIcon-Orange"],
        "red": ["#D92B3A", "#EC959C", "#FFFFFF", "#0E1016", "#FF5F66", "#FFFFFF", "#D92B3A", "#0E1016", "#FF5F66", "#FFFFFF", "AppIcon-Red"],
        "pink": ["#DB3287", "#ED98C3", "#FFFFFF", "#0E1016", "#FF74B5", "#FFFFFF", "#DB3287", "#0E1016", "#FF74B5", "#FFFFFF", "AppIcon-Pink"],
        "purple": ["#7A3FF2", "#BC9FF8", "#FFFFFF", "#0E1016", "#A283FF", "#FFFFFF", "#7A3FF2", "#0E1016", "#A283FF", "#FFFFFF", "AppIcon-Purple"],
        "graphite": ["#F2F2F5", "#A9ABB8", "#0E1016", "#0E1016", "#9698A6", "#FFFFFF", "#7C7E8C", "#0E1016", "#9698A6", "#FFFFFF", "AppIcon-Graphite"],
    ]

    /// The palettes' ids, in the designer's order.
    static let paletteIDs = ["cobalt", "sky", "teal", "green", "gold", "orange", "red", "pink", "purple", "graphite"]

    /// The checkout's app sources, found from this file's path: the
    /// simulator shares the Mac's file system.
    static let appSources = URL(fileURLWithPath: #filePath)
        .deletingLastPathComponent()
        .deletingLastPathComponent()
        .appendingPathComponent("Hawk Nation")

    private func scratchDefaults() throws -> UserDefaults {
        let suite = "BrandThemeTests.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defaults.removePersistentDomain(forName: suite)
        return defaults
    }

    // MARK: Cases

    @Test("Classic and the ten palettes, classic first and the only default")
    func cases() {
        #expect(BrandTheme.allCases.map(\.rawValue) == ["classic"] + Self.paletteIDs)
        #expect(BrandTheme.allCases.first == .classic)
        #expect(BrandTheme.allCases.filter(\.isDefault) == [.classic])
        #expect(BrandTheme.classic.palette == nil)
        for theme in BrandTheme.allCases where !theme.isDefault {
            #expect(theme.palette != nil, "\(theme) has no palette")
        }
        #expect(EnvironmentValues().brandTheme == .classic)
    }

    @Test("Titles are the designer's names")
    func titles() {
        #expect(BrandTheme.classic.title == "Classic")
        for theme in BrandTheme.allCases where !theme.isDefault {
            #expect(theme.title.lowercased() == theme.rawValue)
        }
    }

    // MARK: Storage

    @Test("Stored under settings.theme, as the theme's id")
    func storageKey() throws {
        #expect(BrandTheme.storageKey == "settings.theme")
        let defaults = try scratchDefaults()
        for theme in BrandTheme.allCases {
            defaults.set(theme.rawValue, forKey: BrandTheme.storageKey)
            #expect(BrandTheme.stored(in: defaults) == theme)
        }
    }

    @Test("Nothing stored, or an unknown id, reads as classic")
    func storedDefault() throws {
        let defaults = try scratchDefaults()
        #expect(BrandTheme.stored(in: defaults) == .classic)
        defaults.set("chartreuse", forKey: BrandTheme.storageKey)
        #expect(BrandTheme.stored(in: defaults) == .classic)
    }

    @Test("The retired accent and icon-style settings are dropped, not migrated")
    func retiredKeys() throws {
        #expect(BrandTheme.retiredStorageKeys == ["settings.brandAccent", "settings.brandIconStyle"])
        let defaults = try scratchDefaults()
        defaults.set("ocean", forKey: "settings.brandAccent")
        defaults.set("monogram", forKey: "settings.brandIconStyle")
        BrandTheme.removeRetiredSettings(from: defaults)
        #expect(defaults.object(forKey: "settings.brandAccent") == nil)
        #expect(defaults.object(forKey: "settings.brandIconStyle") == nil)
        #expect(BrandTheme.stored(in: defaults) == .classic)
    }

    // MARK: Palettes

    @Test("Every hex is the designer's, verbatim")
    func hexValues() throws {
        #expect(Set(Self.expected.keys) == Set(Self.paletteIDs))
        for id in Self.paletteIDs {
            let theme = try #require(BrandTheme(rawValue: id))
            let palette = try #require(theme.palette)
            let values = try #require(Self.expected[id])
            let actual = [
                palette.iconLight.background, palette.iconLight.lanes, palette.iconLight.tee,
                palette.iconDark.background, palette.iconDark.lanes, palette.iconDark.tee,
                palette.logoOnLight.lanes, palette.logoOnLight.tee,
                palette.logoOnDark.lanes, palette.logoOnDark.tee,
            ]
            #expect(actual == Array(values.prefix(10)), "\(id)'s colours differ from palettes.json")
        }
    }

    @Test("The accent is the logo's lanes: on light in light appearance, on dark in dark")
    func accent() throws {
        #expect(BrandTheme.classic.accentLightHex == nil)
        #expect(BrandTheme.classic.accentDarkHex == nil)
        #expect(BrandTheme.classic.accentUIColor == nil)
        #expect(BrandTheme.classic.accentColor == Color.accentColor)
        for id in Self.paletteIDs {
            let theme = try #require(BrandTheme(rawValue: id))
            let values = try #require(Self.expected[id])
            #expect(theme.accentLightHex == values[6])
            #expect(theme.accentDarkHex == values[8])

            let color = try #require(theme.accentUIColor)
            let light = color.resolvedColor(with: UITraitCollection(userInterfaceStyle: .light))
            let dark = color.resolvedColor(with: UITraitCollection(userInterfaceStyle: .dark))
            #expect(Self.hex(light) == values[6].dropFirst().uppercased())
            #expect(Self.hex(dark) == values[8].dropFirst().uppercased())
        }
    }

    /// `color`'s sRGB channels as six hex digits.
    private static func hex(_ color: UIColor) -> String {
        var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, alpha: CGFloat = 0
        color.getRed(&red, green: &green, blue: &blue, alpha: &alpha)
        return String(format: "%02X%02X%02X", Int((red * 255).rounded()), Int((green * 255).rounded()), Int((blue * 255).rounded()))
    }

    // MARK: Art

    @Test("Each palette's logo is its image set for the scheme; classic has none of its own")
    func logoNames() throws {
        #expect(BrandTheme.classic.logoImageName(for: .light) == nil)
        #expect(BrandTheme.classic.logoImageName(for: .dark) == nil)
        for id in Self.paletteIDs {
            let theme = try #require(BrandTheme(rawValue: id))
            #expect(theme.logoImageName(for: .light) == "myTeams-logo-\(id)-on-light")
            #expect(theme.logoImageName(for: .dark) == "myTeams-logo-\(id)-on-dark")
        }
    }

    @Test("Every logo and icon preview is in the asset catalog, and classic's logo is still the shipped one")
    func artLoads() throws {
        let shipped = try #require(UIImage(named: "myTeamsLogo"))
        for theme in BrandTheme.allCases {
            for scheme in [ColorScheme.light, .dark] {
                if let name = theme.logoImageName(for: scheme) {
                    let logo = try #require(UIImage(named: name), "No image set \(name)")
                    // The shipped logo's aspect, so a frame holds across themes.
                    #expect(abs(logo.size.width / logo.size.height - shipped.size.width / shipped.size.height) < 0.01)
                }
                let preview = theme.iconPreviewImageName(for: scheme)
                #expect(UIImage(named: preview) != nil, "No image set \(preview)")
            }
        }
    }

    // MARK: App icons

    @Test("Each palette names its alternate icon; classic the primary")
    func appIconNames() throws {
        #expect(BrandTheme.classic.appIconName == nil)
        for id in Self.paletteIDs {
            let theme = try #require(BrandTheme(rawValue: id))
            let values = try #require(Self.expected[id])
            #expect(theme.appIconName == values[10])
            #expect(theme.appIconName == "AppIcon-\(theme.title)")
        }
        let names = BrandTheme.allCases.compactMap(\.appIconName)
        #expect(Set(names).count == Self.paletteIDs.count)
    }

    @Test("Info.plist's alternate icons are exactly the AppIcon-* and TeamIcon-* sets in the asset catalog")
    func infoPlistMatchesAppIconSets() throws {
        let plistURL = Self.appSources.appendingPathComponent("Info.plist")
        let data = try Data(contentsOf: plistURL)
        let plist = try #require(try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any])

        let assets = Self.appSources.appendingPathComponent("Resources/Assets.xcassets")
        let sets = try FileManager.default.contentsOfDirectory(atPath: assets.path)
            .filter { $0.hasPrefix("AppIcon-") && $0.hasSuffix(".appiconset") }
            .map { String($0.dropLast(".appiconset".count)) }
        #expect(Set(sets) == Set(BrandTheme.allCases.compactMap(\.appIconName)))
        // The team icons, one set per look the app matches against.
        let teamSets = try FileManager.default.contentsOfDirectory(atPath: assets.path)
            .filter { $0.hasPrefix("TeamIcon-") && $0.hasSuffix(".appiconset") }
            .map { String($0.dropLast(".appiconset".count)) }
        #expect(Set(teamSets) == Set(TeamIcon.looks.map(\.iconName)))
        let listed = Set(sets).union(teamSets)
        // The primary icon is still there, and still the primary.
        #expect(FileManager.default.fileExists(atPath: assets.appendingPathComponent("AppIcon.appiconset/Contents.json").path))

        for key in ["CFBundleIcons", "CFBundleIcons~ipad"] {
            let icons = try #require(plist[key] as? [String: Any], "No \(key)")
            let primary = try #require(icons["CFBundlePrimaryIcon"] as? [String: Any])
            #expect(primary["CFBundleIconName"] as? String == "AppIcon")

            let alternates = try #require(icons["CFBundleAlternateIcons"] as? [String: Any])
            #expect(Set(alternates.keys) == listed, "\(key)'s alternates differ from the asset catalog")
            for (name, entry) in alternates {
                let entry = try #require(entry as? [String: Any])
                #expect(entry["CFBundleIconName"] as? String == name, "\(key).\(name) names another icon")
                let contents = assets.appendingPathComponent("\(name).appiconset/Contents.json")
                #expect(FileManager.default.fileExists(atPath: contents.path), "No \(name).appiconset")
            }
        }
    }

    @Test("The built app lists every theme's alternate icon")
    func bundleListsAlternateIcons() throws {
        // The tests run hosted in the app, so this is the app's Info.plist
        // as built, after the asset catalog compiler's additions.
        let icons = try #require(Bundle.main.infoDictionary?["CFBundleIcons"] as? [String: Any])
        let alternates = try #require(icons["CFBundleAlternateIcons"] as? [String: Any])
        for name in BrandTheme.allCases.compactMap(\.appIconName) {
            #expect(alternates[name] != nil, "The app doesn't list \(name)")
        }
        for name in TeamIcon.looks.map(\.iconName) {
            #expect(alternates[name] != nil, "The app doesn't list \(name)")
        }
    }

    // MARK: Team icons

    @Test("The project compiles every alternate icon the plist lists, and each team icon has its four sizes")
    func projectCompilesTeamIcons() throws {
        let project = Self.appSources
            .deletingLastPathComponent()
            .appendingPathComponent("myTeams.xcodeproj/project.pbxproj")
        let text = try String(contentsOf: project, encoding: .utf8)
        let settings = text.components(separatedBy: "\n")
            .filter { $0.contains("ASSETCATALOG_COMPILER_ALTERNATE_APPICON_NAMES") }
        #expect(settings.count == 2)
        let wanted = Set(BrandTheme.allCases.compactMap(\.appIconName) + TeamIcon.looks.map(\.iconName))
        for line in settings {
            let names = line.components(separatedBy: "\"").dropFirst().first?.components(separatedBy: " ") ?? []
            #expect(Set(names) == wanted)
        }

        let assets = Self.appSources.appendingPathComponent("Resources/Assets.xcassets")
        for look in TeamIcon.looks {
            let folder = assets.appendingPathComponent("\(look.iconName).appiconset")
            for pixels in [120, 152, 167, 180] {
                let image = try #require(UIImage(contentsOfFile: folder.appendingPathComponent("\(pixels).png").path), "No \(pixels) px image for \(look.iconName)")
                #expect(image.size.width * image.scale == CGFloat(pixels))
            }
        }
    }

    @Test("The shipped looks are distinct colour pairs whose lanes stand out from their field")
    func looksAreUsable() {
        #expect(TeamIcon.looks.count == 128)
        #expect(Set(TeamIcon.looks).count == TeamIcon.looks.count)
        for look in TeamIcon.looks {
            #expect(TeamIcon.oklab(look.field) != nil && TeamIcon.oklab(look.lanes) != nil, "\(look.iconName) isn't two colours")
            #expect(look.field == look.field.uppercased() && look.lanes == look.lanes.uppercased())
            #expect((TeamIcon.distance(look.field, look.lanes) ?? 0) >= TeamIcon.minimumLanesDistance, "\(look.iconName)'s lanes vanish")
        }
    }

    @Test("A team's own colours ask for its field and lanes; lanes too close to the field become ink")
    func wantedLook() {
        #expect(TeamIcon.wanted(colorHex: "0051ba", alternateColorHex: "e8000d") == TeamIcon.Look(field: "0051BA", lanes: "E8000D"))
        // No second colour, or one that isn't a colour: white lanes.
        #expect(TeamIcon.wanted(colorHex: "E31837", alternateColorHex: "")?.lanes == TeamIcon.lightInk)
        #expect(TeamIcon.wanted(colorHex: "E31837", alternateColorHex: "red")?.lanes == TeamIcon.lightInk)
        // A second colour the field would swallow: white on a dark field,
        // near-black on a pale one.
        #expect(TeamIcon.wanted(colorHex: "000000", alternateColorHex: "0B1B3D")?.lanes == TeamIcon.lightInk)
        #expect(TeamIcon.wanted(colorHex: "FFFFFF", alternateColorHex: "F2F2F5")?.lanes == TeamIcon.darkInk)
        #expect(TeamIcon.wanted(colorHex: "FFFFFF", alternateColorHex: "")?.lanes == TeamIcon.darkInk)
        // Not a colour: no look.
        #expect(TeamIcon.wanted(colorHex: "", alternateColorHex: "FFFFFF") == nil)
    }

    @Test("The bundled teams get their exact colours; every team gets some icon")
    func looksForTeams() throws {
        let jayhawks = try #require(TeamCatalog.seeded(league: .mensCollegeBasketball, espnID: "2305"))
        #expect(TeamIcon.look(for: jayhawks) == TeamIcon.Look(field: "0051BA", lanes: "E8000D"))
        let chiefs = try #require(TeamCatalog.seeded(league: .nfl, espnID: "12"))
        #expect(TeamIcon.look(for: chiefs) == TeamIcon.Look(field: "E31837", lanes: "FFB612"))
        let royals = try #require(TeamCatalog.seeded(league: .mlb, espnID: "7"))
        #expect(TeamIcon.look(for: royals) == TeamIcon.Look(field: "004687", lanes: "7AB2DD"))
        let sporting = try #require(TeamCatalog.seeded(league: .mls, espnID: "186"))
        #expect(TeamIcon.look(for: sporting) == TeamIcon.Look(field: "002A5C", lanes: "A7C6ED"))

        // A team the feed gives no colour still has one.
        let placeholder = try #require(TeamRef.placeholder(id: "basketball/mens-college-basketball:150"))
        let look = try #require(TeamIcon.look(for: placeholder))
        #expect(TeamIcon.looks.contains(look))

        // The nearest look to a colour pair close to a shipped one is that one.
        let nearChiefs = try #require(TeamIcon.wanted(colorHex: "E21A38", alternateColorHex: "FFB510"))
        #expect(TeamIcon.nearest(to: nearChiefs) == TeamIcon.Look(field: "E31837", lanes: "FFB612"))
        #expect(TeamIcon.nearest(to: nearChiefs, among: []) == nil)
    }

    @Test("Purple is refused: the theme, and any team icon on a purple field; blue, navy and pink are not purple")
    func purpleIsRefused() {
        #expect(BrandTheme.purple.isRefused)
        #expect(BrandTheme.allCases.filter(\.isRefused) == [.purple])

        // The purple theme, Kansas State, the Lakers, LSU, a lilac.
        for hex in ["7A3FF2", "512888", "552583", "461D7C", "B38FCF"] {
            #expect(TeamIcon.isPurple(hex), "\(hex) is a purple")
        }
        // The brand blue, cobalt, the Jayhawks' blue, navy, the Ravens'
        // indigo, pink, red, black, white, and nothing at all.
        for hex in ["0B5CE0", "2443F2", "0051BA", "002A5C", "241773", "DB3287", "E31837", "000000", "FFFFFF", ""] {
            #expect(!TeamIcon.isPurple(hex), "\(hex) isn't a purple")
        }
        #expect(TeamIcon.isRefused(TeamIcon.Look(field: "552583", lanes: "FDB927")))
        #expect(!TeamIcon.isRefused(TeamIcon.Look(field: "0051BA", lanes: "E8000D")))
        // Gold lanes don't make a field purple, nor purple lanes a gold one.
        #expect(!TeamIcon.isRefused(TeamIcon.Look(field: "FDB927", lanes: "552583")))
        // Some shipped looks are refused; most are not.
        let refused = TeamIcon.looks.filter(TeamIcon.isRefused)
        #expect(!refused.isEmpty && refused.count < TeamIcon.looks.count / 8)
    }

    @MainActor
    @Test("A team icon, when one is picked, is the icon wanted; else the theme's")
    func wantedIcon() {
        #expect(AppIconSwitcher.wantedIconName(theme: .classic, teamIconName: "") == nil)
        #expect(AppIconSwitcher.wantedIconName(theme: .red, teamIconName: "") == "AppIcon-Red")
        #expect(AppIconSwitcher.wantedIconName(theme: .red, teamIconName: "TeamIcon-0051BA-E8000D") == "TeamIcon-0051BA-E8000D")
        #expect(TeamIcon.Look(field: "0051BA", lanes: "E8000D").iconName == "TeamIcon-0051BA-E8000D")
    }

    @MainActor
    @Test("The refusal is the app's own: nothing is fetched for it")
    func refusalIsDrawn() throws {
        #expect(MagicWordView.stay == .seconds(3.5))
        // No film clip, and no address to fetch one from, in the sources.
        let source = try String(
            contentsOf: Self.appSources.appendingPathComponent("Home Menus/ThemeSettingsView.swift"),
            encoding: .utf8
        )
        #expect(!source.contains("tenor.com") && !source.contains("giphy.com") && !source.contains(".gif"))
    }

    // MARK: Onboarding

    @MainActor
    @Test("A fresh install is offered the theme step; an earlier install never is")
    func onboardingFreshAndExisting() throws {
        let fresh = try scratchDefaults()
        ThemeOnboarding.prepare(defaults: fresh, isExistingInstall: false, environment: [:])
        #expect(ThemeOnboarding.isPending(in: fresh))

        let existing = try scratchDefaults()
        ThemeOnboarding.prepare(defaults: existing, isExistingInstall: true, environment: [:])
        #expect(!ThemeOnboarding.isPending(in: existing))
        #expect(BrandTheme.stored(in: existing) == .classic)
    }

    @MainActor
    @Test("Once finished or skipped, the step is never offered again")
    func onboardingNeverRepeats() throws {
        #expect(ThemeOnboarding.completedKey == "onboarding.themeStep.completed")
        let defaults = try scratchDefaults()
        ThemeOnboarding.prepare(defaults: defaults, isExistingInstall: false, environment: [:])
        ThemeOnboarding.complete(in: defaults)
        for _ in 0..<2 {
            // Relaunched: a fresh install's signals or not, still done.
            ThemeOnboarding.prepare(defaults: defaults, isExistingInstall: false, environment: [:])
            #expect(!ThemeOnboarding.isPending(in: defaults))
        }
    }

    @MainActor
    @Test("An earlier install is detected from the settings it already stored")
    func existingInstallDetection() throws {
        let shared = try scratchDefaults()
        let defaults = try scratchDefaults()
        #expect(!ThemeOnboarding.isExistingInstall(defaults: defaults, sharedDefaults: shared))

        defaults.set("dark", forKey: AppAppearance.storageKey)
        #expect(ThemeOnboarding.isExistingInstall(defaults: defaults, sharedDefaults: shared))

        let accentOnly = try scratchDefaults()
        accentOnly.set("ocean", forKey: "settings.brandAccent")
        #expect(ThemeOnboarding.isExistingInstall(defaults: accentOnly, sharedDefaults: shared))

        let seeded = try scratchDefaults()
        seeded.set(true, forKey: FavoritesCodec.seededKey)
        #expect(ThemeOnboarding.isExistingInstall(defaults: try scratchDefaults(), sharedDefaults: seeded))
    }

    #if DEBUG
    @MainActor
    @Test("UI-test launches skip the step unless they ask for it")
    func onboardingLaunchEnvironment() throws {
        let uiTest = try scratchDefaults()
        ThemeOnboarding.prepare(defaults: uiTest, isExistingInstall: false, environment: ["MYTEAMS_FAVORITES": "none"])
        #expect(!ThemeOnboarding.isPending(in: uiTest))

        let asked = try scratchDefaults()
        ThemeOnboarding.complete(in: asked)
        ThemeOnboarding.prepare(defaults: asked, isExistingInstall: true, environment: ["MYTEAMS_ONBOARDING": "1", "MYTEAMS_FAVORITES": "none"])
        #expect(ThemeOnboarding.isPending(in: asked))
    }
    #endif
}

// MARK: - Link colour

/// Every brand theme's link colour (`Theme.Palette.link`): its accent,
/// clamped until it reads on each surface a link sits on.
@Suite("Brand theme link colour")
struct BrandThemeLinkTests {
    @Test("Classic's link accent is the asset's; every other theme's is its lanes")
    func linkAccents() throws {
        #expect(BrandTheme.classic.linkAccent == .classic)
        for theme in BrandTheme.allCases where !theme.isDefault {
            let accent = theme.linkAccent
            let light = try #require(theme.accentLightHex)
            let dark = try #require(theme.accentDarkHex)
            #expect("#" + accent.lightHex == light)
            #expect("#" + accent.darkHex == dark)
            #expect(accent.lightHighContrastHex == nil)
            #expect(accent.darkHighContrastHex == nil)
        }
    }

    @Test("Every theme's link reads at 4.5:1 on every surface, in both schemes, and at 7:1 under Increase Contrast")
    func everyThemeReads() {
        for theme in BrandTheme.allCases {
            for scheme in [ColorScheme.light, .dark] {
                for surface in Theme.Palette.LinkSurface.allCases {
                    for contrast in [ColorSchemeContrast.standard, .increased] {
                        let link = Theme.Palette.linkHex(accent: theme.linkAccent, scheme: scheme, contrast: contrast, surface: surface)
                        let minimum = contrast == .increased ? Theme.Palette.linkIncreasedContrast : Theme.Palette.linkMinimumContrast
                        for background in Theme.Palette.linkSurfaceHexes(scheme: scheme, surface: surface) {
                            let ratio = TeamColors.contrastRatio(link, background) ?? 0
                            #expect(ratio >= minimum, "\(theme) \(scheme) \(surface) \(contrast): \(link) on \(background) is \(ratio)")
                        }
                    }
                }
            }
        }
    }

    @Test("A theme's link reads on the seed teams' tinted pages")
    func everyThemeOnTeamPages() {
        for theme in BrandTheme.allCases {
            let light = Theme.Palette.linkHex(accent: theme.linkAccent, scheme: .light)
            let dark = Theme.Palette.linkHex(accent: theme.linkAccent, scheme: .dark)
            for fill in ["E31837", "0051BA", "004687", "002A5C"] {
                let lightTop = Theme.Ambient.topGlow(fill: fill, scheme: .light)
                let lightField = Theme.Ambient.pageField(fill: fill, scheme: .light)
                let darkField = Theme.Ambient.pageField(fill: fill, scheme: .dark)
                #expect((TeamColors.contrastRatio(light, lightTop) ?? 0) >= 4.5, "\(theme): \(light) on \(lightTop)")
                #expect((TeamColors.contrastRatio(light, lightField) ?? 0) >= 4.5, "\(theme): \(light) on \(lightField)")
                #expect((TeamColors.contrastRatio(dark, darkField) ?? 0) >= 4.5, "\(theme): \(dark) on \(darkField)")
            }
        }
    }

    @Test("An accent that already reads is the link, unchanged")
    func unchangedWhenItReads() {
        #expect(Theme.Palette.linkHex(accent: BrandTheme.classic.linkAccent, scheme: .light) == "0051BA")
        #expect(Theme.Palette.linkHex(accent: BrandTheme.classic.linkAccent, scheme: .dark) == "4C8DF6")
        #expect(Theme.Palette.linkHex(accent: BrandTheme.cobalt.linkAccent, scheme: .light) == "2443F2")
    }
}
