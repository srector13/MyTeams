//
//  BrandTheme.swift
//  myTeams
//
//  Created by Stephen Rector on 10/9/26.
//  Copyright © 2026 Stephen Rector. All rights reserved.
//

import OSLog
import SwiftUI
import UIKit

private let logger = Logger(subsystem: "com.myTeams", category: "brandTheme")

/// The reader's brand theme: one of the designer's palettes, which sets the
/// app's tint, the myTeams logo drawn in the app and the iOS app icon
/// together. Stored in `UserDefaults` under `storageKey` and applied to the
/// whole app at the root (`MyTeamsApp`, `View.brandTheme(_:)`), like
/// `AppAppearance`.
///
/// `classic` is the shipped blue and changes nothing: it tints with the
/// asset catalog's own `AccentColor`, draws the shipped `myTeamsLogo` art
/// and keeps the primary app icon.
///
/// Every other theme's colours are the designer's (`palettes.json`), copied
/// here verbatim. Its accent is the logo's lanes: `logoOnLight.lanes` in
/// light appearance, `logoOnDark.lanes` in dark. Its logo is the image set
/// `myTeams-logo-<id>-on-light` / `-on-dark`, and its icon the
/// `AppIcon-<Name>` alternate icon (Info.plist's `CFBundleAlternateIcons`).
///
/// Not "Theme": that is the app's design-system namespace (`Theme.swift`).
enum BrandTheme: String, CaseIterable, Identifiable, Sendable {
    /// The shipped brand blue, logo and icon.
    case classic
    case cobalt
    case sky
    case teal
    case green
    case gold
    case orange
    case red
    case pink
    case purple
    case graphite

    /// The `UserDefaults` key the theme's `rawValue` is stored under.
    static let storageKey = "settings.theme"

    /// Keys the retired accent and icon-style settings were stored under.
    /// Not carried over: `removeRetiredSettings(from:)` drops them, and
    /// every install starts on `classic`.
    static let retiredStorageKeys = ["settings.brandAccent", "settings.brandIconStyle"]

    var id: String { rawValue }

    /// Whether this is the shipped look, which leaves the app as it was.
    var isDefault: Bool { self == .classic }

    /// Purple can't be picked: a tap on it is refused with a wagging
    /// finger (`MagicWordView`), and the theme goes back to `classic`.
    var isRefused: Bool { self == .purple }

    var title: String {
        switch self {
        case .classic: "Classic"
        case .cobalt: "Cobalt"
        case .sky: "Sky"
        case .teal: "Teal"
        case .green: "Green"
        case .gold: "Gold"
        case .orange: "Orange"
        case .red: "Red"
        case .pink: "Pink"
        case .purple: "Purple"
        case .graphite: "Graphite"
        }
    }

    /// The theme stored in `defaults`; `classic` when none is, or an id
    /// this build doesn't know.
    static func stored(in defaults: UserDefaults = .standard) -> BrandTheme {
        defaults.string(forKey: storageKey).flatMap(BrandTheme.init(rawValue:)) ?? .classic
    }

    /// Drops the retired accent and icon-style settings.
    static func removeRetiredSettings(from defaults: UserDefaults = .standard) {
        for key in retiredStorageKeys {
            defaults.removeObject(forKey: key)
        }
    }

    // MARK: Palette

    /// An app icon's colours, as the designer drew them: the background,
    /// the arches ("lanes") and the T ("tee"). The icons themselves are
    /// rendered from these by `scripts/app-icon/generate.js`: the
    /// background as the hero's field, lit from above in light appearance
    /// and from behind the mark in dark, with the lanes as three layers of
    /// glass over it.
    struct IconColors: Equatable, Sendable {
        let background: String
        let lanes: String
        let tee: String
    }

    /// A logo's colours, on a light or a dark background.
    struct LogoColors: Equatable, Sendable {
        let lanes: String
        let tee: String
    }

    /// A theme's colours, as `#RRGGBB`, from the designer's `palettes.json`.
    struct Palette: Equatable, Sendable {
        let iconLight: IconColors
        let iconDark: IconColors
        let logoOnLight: LogoColors
        let logoOnDark: LogoColors
    }

    /// The designer's colours; `nil` for `classic`, which is the asset
    /// catalog's.
    var palette: Palette? {
        switch self {
        case .classic:
            nil
        case .cobalt:
            Palette(
                iconLight: .init(background: "#2443F2", lanes: "#92A1F8", tee: "#FFFFFF"),
                iconDark: .init(background: "#0E1016", lanes: "#5673FF", tee: "#FFFFFF"),
                logoOnLight: .init(lanes: "#2443F2", tee: "#0E1016"),
                logoOnDark: .init(lanes: "#5673FF", tee: "#FFFFFF")
            )
        case .sky:
            Palette(
                iconLight: .init(background: "#168FE0", lanes: "#8AC7F0", tee: "#FFFFFF"),
                iconDark: .init(background: "#0E1016", lanes: "#5CC0FF", tee: "#FFFFFF"),
                logoOnLight: .init(lanes: "#168FE0", tee: "#0E1016"),
                logoOnDark: .init(lanes: "#5CC0FF", tee: "#FFFFFF")
            )
        case .teal:
            Palette(
                iconLight: .init(background: "#0E8F84", lanes: "#86C7C2", tee: "#FFFFFF"),
                iconDark: .init(background: "#0E1016", lanes: "#2DD4BF", tee: "#FFFFFF"),
                logoOnLight: .init(lanes: "#0E8F84", tee: "#0E1016"),
                logoOnDark: .init(lanes: "#2DD4BF", tee: "#FFFFFF")
            )
        case .green:
            Palette(
                iconLight: .init(background: "#15964A", lanes: "#8ACAA4", tee: "#FFFFFF"),
                iconDark: .init(background: "#0E1016", lanes: "#3DDC84", tee: "#FFFFFF"),
                logoOnLight: .init(lanes: "#15964A", tee: "#0E1016"),
                logoOnDark: .init(lanes: "#3DDC84", tee: "#FFFFFF")
            )
        case .gold:
            Palette(
                iconLight: .init(background: "#F5B81F", lanes: "#FADC8F", tee: "#0E1016"),
                iconDark: .init(background: "#0E1016", lanes: "#FFC83D", tee: "#FFFFFF"),
                logoOnLight: .init(lanes: "#B97A00", tee: "#0E1016"),
                logoOnDark: .init(lanes: "#FFC83D", tee: "#FFFFFF")
            )
        case .orange:
            Palette(
                iconLight: .init(background: "#E85A10", lanes: "#F4AC88", tee: "#FFFFFF"),
                iconDark: .init(background: "#0E1016", lanes: "#FF8A3D", tee: "#FFFFFF"),
                logoOnLight: .init(lanes: "#E85A10", tee: "#0E1016"),
                logoOnDark: .init(lanes: "#FF8A3D", tee: "#FFFFFF")
            )
        case .red:
            Palette(
                iconLight: .init(background: "#D92B3A", lanes: "#EC959C", tee: "#FFFFFF"),
                iconDark: .init(background: "#0E1016", lanes: "#FF5F66", tee: "#FFFFFF"),
                logoOnLight: .init(lanes: "#D92B3A", tee: "#0E1016"),
                logoOnDark: .init(lanes: "#FF5F66", tee: "#FFFFFF")
            )
        case .pink:
            Palette(
                iconLight: .init(background: "#DB3287", lanes: "#ED98C3", tee: "#FFFFFF"),
                iconDark: .init(background: "#0E1016", lanes: "#FF74B5", tee: "#FFFFFF"),
                logoOnLight: .init(lanes: "#DB3287", tee: "#0E1016"),
                logoOnDark: .init(lanes: "#FF74B5", tee: "#FFFFFF")
            )
        case .purple:
            Palette(
                iconLight: .init(background: "#7A3FF2", lanes: "#BC9FF8", tee: "#FFFFFF"),
                iconDark: .init(background: "#0E1016", lanes: "#A283FF", tee: "#FFFFFF"),
                logoOnLight: .init(lanes: "#7A3FF2", tee: "#0E1016"),
                logoOnDark: .init(lanes: "#A283FF", tee: "#FFFFFF")
            )
        case .graphite:
            Palette(
                iconLight: .init(background: "#F2F2F5", lanes: "#A9ABB8", tee: "#0E1016"),
                iconDark: .init(background: "#0E1016", lanes: "#9698A6", tee: "#FFFFFF"),
                logoOnLight: .init(lanes: "#7C7E8C", tee: "#0E1016"),
                logoOnDark: .init(lanes: "#9698A6", tee: "#FFFFFF")
            )
        }
    }

    /// The alternate app icon (`AppIcon-<Name>.appiconset`, listed in
    /// Info.plist); `nil` for `classic`, the primary icon.
    var appIconName: String? {
        switch self {
        case .classic: nil
        case .cobalt: "AppIcon-Cobalt"
        case .sky: "AppIcon-Sky"
        case .teal: "AppIcon-Teal"
        case .green: "AppIcon-Green"
        case .gold: "AppIcon-Gold"
        case .orange: "AppIcon-Orange"
        case .red: "AppIcon-Red"
        case .pink: "AppIcon-Pink"
        case .purple: "AppIcon-Purple"
        case .graphite: "AppIcon-Graphite"
        }
    }

    /// The tint, light appearance: the logo's lanes on light.
    var accentLightHex: String? { palette?.logoOnLight.lanes }

    /// The tint, dark appearance: the logo's lanes on dark.
    var accentDarkHex: String? { palette?.logoOnDark.lanes }

    /// The logo's image set for `scheme`: `myTeams-logo-<id>-on-light` or
    /// `-on-dark`. `nil` for `classic`, whose art is the shipped
    /// `myTeamsLogo` (or the art a caller names, `BrandLogoMark.art`).
    func logoImageName(for scheme: ColorScheme) -> String? {
        guard !isDefault else { return nil }
        return "myTeams-logo-\(rawValue)-on-\(scheme == .dark ? "dark" : "light")"
    }

    /// A preview of the theme's app icon for `scheme`, for the theme
    /// pickers: `myTeams-icon-<id>-light` or `-dark`, the designer's icon
    /// art (for `classic`, the primary `AppIcon`'s own PNGs). An alternate
    /// app icon can't be loaded as an image, so the previews are image sets
    /// of their own.
    func iconPreviewImageName(for scheme: ColorScheme) -> String {
        "myTeams-icon-\(rawValue)-\(scheme == .dark ? "dark" : "light")"
    }

    // MARK: Colours

    /// The tint as a UIKit colour that follows the appearance; `nil` for
    /// `classic`, which keeps the asset's `AccentColor`.
    var accentUIColor: UIColor? {
        guard let light = accentLightHex.flatMap(Self.uiColor),
              let dark = accentDarkHex.flatMap(Self.uiColor) else { return nil }
        return UIColor { traits in
            traits.userInterfaceStyle == .dark ? dark : light
        }
    }

    /// The tint: the asset's `AccentColor` for `classic`, the lanes
    /// otherwise, following the appearance.
    var accentColor: Color {
        accentUIColor.map { Color(uiColor: $0) } ?? .accentColor
    }

    /// The theme's own accent for a swatch: `classic`'s is the asset's
    /// `AccentColor` by name, not `.accentColor`, which follows whatever
    /// tint the swatch sits under (another theme's, once one is picked).
    var swatchColor: Color {
        accentUIColor.map { Color(uiColor: $0) } ?? Color("AccentColor")
    }

    /// A `#RRGGBB` (or bare six-digit) colour; `nil` for anything else.
    private static func uiColor(_ hex: String) -> UIColor? {
        let digits = hex.trimmingCharacters(in: .whitespacesAndNewlines).trimmingPrefix("#")
        guard digits.count == 6, let value = UInt32(digits, radix: 16) else { return nil }
        return UIColor(
            red: CGFloat((value >> 16) & 0xFF) / 255,
            green: CGFloat((value >> 8) & 0xFF) / 255,
            blue: CGFloat(value & 0xFF) / 255,
            alpha: 1
        )
    }
}

extension EnvironmentValues {
    /// The reader's brand theme, set at the root (`View.brandTheme(_:)`).
    @Entry var brandTheme: BrandTheme = .classic
}

// MARK: - Root

extension View {
    /// Applies `theme` to everything under the view: the SwiftUI tint
    /// (`.tint` shape styles, controls, links), `\.brandTheme` for the
    /// logo, and the window's UIKit tint (alerts, menus, sheets UIKit
    /// presents). For the app's root view only.
    ///
    /// `classic` overrides nothing: the tint is the asset's `AccentColor`
    /// either way, and the window is left alone.
    func brandTheme(_ theme: BrandTheme) -> some View {
        tint(theme.accentColor)
            .environment(\.brandTheme, theme)
            .background {
                WindowTint(color: theme.accentUIColor)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
    }
}

/// Sets its window's `tintColor`, which UIKit's own views inherit;
/// `nil` puts back the one the window had.
private struct WindowTint: UIViewRepresentable {
    let color: UIColor?

    func makeUIView(context: Context) -> WindowTintView {
        WindowTintView()
    }

    func updateUIView(_ view: WindowTintView, context: Context) {
        view.color = color
    }

    final class WindowTintView: UIView {
        var color: UIColor? {
            didSet { apply() }
        }

        /// Whether this view has set the window's tint, so the shipped
        /// blue never touches it.
        private var overrides = false

        override func didMoveToWindow() {
            super.didMoveToWindow()
            apply()
        }

        private func apply() {
            guard let window, color != nil || overrides else { return }
            window.tintColor = color
            overrides = color != nil
        }
    }
}

// MARK: - Logo

/// The myTeams logo in the reader's theme: the designer's art for the
/// theme and the colour scheme on screen (`BrandTheme.logoImageName(for:)`),
/// or, for `classic`, `art` — the shipped `myTeamsLogo`, whose asset picks
/// its own light and dark variants — unchanged.
///
/// Resizable and aspect-fit, like the `Image` it stands in for: frame it.
/// Every theme's art is on the shipped logo's canvas (1592 x 1120 against
/// 798 x 561, the same aspect), so a frame holds across themes.
struct BrandLogoMark: View {
    /// The art for `classic`.
    var art: String = "myTeamsLogo"
    /// The theme to draw; the environment's (the reader's) when `nil`. The
    /// theme pickers pass each tile's own.
    var theme: BrandTheme?

    @Environment(\.brandTheme) private var environmentTheme
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Image((theme ?? environmentTheme).logoImageName(for: colorScheme) ?? art)
            .resizable()
            .scaledToFit()
    }
}

// MARK: - App icon

/// Switches the iOS app icon to a theme's (`BrandTheme.appIconName`): the
/// primary icon for `classic`, an `AppIcon-<Name>` alternate otherwise.
///
/// iOS tells the reader with an alert of its own each time the icon
/// changes; the app can't suppress it. Errors are logged and otherwise
/// ignored — the theme still applies in the app — and if a themed icon
/// can't be set while another themed icon is showing, the icon falls back
/// to the classic one rather than staying on a theme the reader left.
@MainActor
enum AppIconSwitcher {
    /// The theme whose icon iOS shows, from `alternateIconName`; `classic`
    /// for the primary icon, or an alternate this build doesn't name.
    static var currentTheme: BrandTheme {
        guard let name = UIApplication.shared.alternateIconName else { return .classic }
        return BrandTheme.allCases.first { $0.appIconName == name } ?? .classic
    }

    /// The icon iOS should be showing: the reader's team icon when they
    /// picked one (`TeamIcon`), else `theme`'s; `nil` for the primary icon.
    static func wantedIconName(theme: BrandTheme, teamIconName: String) -> String? {
        teamIconName.isEmpty ? theme.appIconName : teamIconName
    }

    /// Whether iOS is showing the icon asked for.
    static func shows(_ name: String?) -> Bool {
        UIApplication.shared.alternateIconName == name
    }

    /// Asks iOS for `theme`'s icon, unless it is already showing or the
    /// device can't change icons. Whether the icon is `theme`'s afterwards.
    @discardableResult
    static func apply(_ theme: BrandTheme) async -> Bool {
        await apply(iconName: theme.appIconName)
    }

    /// Asks iOS for the alternate icon `name` (`nil` for the primary),
    /// unless it is already showing or the device can't change icons.
    /// Whether the icon is that one afterwards.
    @discardableResult
    static func apply(iconName name: String?) async -> Bool {
        let application = UIApplication.shared
        guard application.supportsAlternateIcons else { return name == nil }
        guard application.alternateIconName != name else { return true }
        guard let error = await setAlternateIconName(name) else { return true }
        logger.error("Could not set the app icon \(name ?? "AppIcon", privacy: .public): \(error.localizedDescription, privacy: .public)")
        // Back to the classic icon, so the icon never shows a theme other
        // than the reader's.
        if name != nil, application.alternateIconName != nil {
            _ = await setAlternateIconName(nil)
        }
        return false
    }

    /// `UIApplication.setAlternateIconName(_:completionHandler:)`, its
    /// error returned rather than thrown.
    private static func setAlternateIconName(_ name: String?) async -> (any Error)? {
        await withCheckedContinuation { continuation in
            UIApplication.shared.setAlternateIconName(name) { error in
                continuation.resume(returning: error)
            }
        }
    }
}

// MARK: - Team icons

/// App icons in a team's colours: the team colour as the field and its
/// second colour as the lanes, for each team the reader follows
/// (`TeamIconPicker`). Only the icon: the accent stays the theme's.
///
/// iOS can only switch to icons that shipped inside the app, so a team's
/// icon can't be drawn from its colours on the phone. The app ships
/// `looks`, colour pairs chosen to sit close to every team's in the
/// leagues the picker lists (`scripts/app-icon`), and a team gets the one
/// nearest its own.
enum TeamIcon {
    /// The followed team whose icon is on, by id; empty for none.
    static let teamKey = "settings.teamIcon.team"
    /// That icon's name (`Look.iconName`), kept beside the team so the
    /// icon can be applied without resolving the team again; empty for
    /// none, when the theme's icon shows.
    static let nameKey = "settings.teamIcon.name"

    /// The two colours an icon is drawn from, as six hex digits each.
    struct Look: Hashable, Sendable {
        let field: String
        let lanes: String

        /// The icon's set in the asset catalog, and its name to iOS.
        var iconName: String { "TeamIcon-\(field)-\(lanes)" }

        /// Whether the lanes are ink, drawn as glass over the field,
        /// rather than a second team colour drawn solid.
        var lanesAreInk: Bool { lanes == TeamIcon.lightInk || lanes == TeamIcon.darkInk }
    }

    /// The lanes on a field its second colour would vanish into.
    static let lightInk = "FFFFFF"
    static let darkInk = "0E1016"

    /// How much the lanes count against the field when two looks are
    /// compared: the field is most of the icon.
    static let lanesWeight = 0.55

    /// Closer than this (100 x the distance in OKLab) and the lanes would
    /// not stand out from the field.
    static let minimumLanesDistance = 26.0

    /// A colour in OKLab, as three coordinates; `nil` for anything that is
    /// not six hex digits.
    static func oklab(_ hex: String) -> (l: Double, a: Double, b: Double)? {
        guard let color = TeamColors.oklch(hex: hex) else { return nil }
        let radians = color.hue * Double.pi / 180
        return (color.lightness, color.chroma * cos(radians), color.chroma * sin(radians))
    }

    /// 100 x the distance between two colours in OKLab; `nil` when either
    /// is not a colour.
    static func distance(_ first: String, _ second: String) -> Double? {
        guard let a = oklab(first), let b = oklab(second) else { return nil }
        let dl = a.l - b.l, da = a.a - b.a, db = a.b - b.b
        return 100 * (dl * dl + da * da + db * db).squareRoot()
    }

    /// The look a team's own colours ask for: its colour as the field and
    /// its second colour as the lanes, or ink (white, or near-black on a
    /// pale field) where the second colour is missing or too close to the
    /// first to show.
    static func wanted(colorHex: String, alternateColorHex: String) -> Look? {
        let field = colorHex.uppercased()
        guard let fieldLab = oklab(field) else { return nil }
        let ink = fieldLab.l < 0.8 ? lightInk : darkInk
        // No second colour: white.
        let given = alternateColorHex.uppercased()
        let alternate = oklab(given) == nil ? lightInk : given
        let gap = distance(field, alternate) ?? 0
        return Look(field: field, lanes: gap < minimumLanesDistance ? ink : alternate)
    }

    /// How far apart two looks are: their fields, and their lanes at
    /// `lanesWeight`.
    static func distance(_ first: Look, _ second: Look) -> Double {
        guard let f1 = oklab(first.field), let f2 = oklab(second.field),
              let l1 = oklab(first.lanes), let l2 = oklab(second.lanes)
        else { return .infinity }
        let w = lanesWeight
        let terms = [
            f1.l - f2.l, f1.a - f2.a, f1.b - f2.b,
            w * (l1.l - l2.l), w * (l1.a - l2.a), w * (l1.b - l2.b),
        ]
        return 100 * terms.reduce(0) { $0 + $1 * $1 }.squareRoot()
    }

    /// The shipped look nearest `wanted`; the first of equals.
    static func nearest(to wanted: Look, among candidates: [Look] = looks) -> Look? {
        var best: Look?
        var bestGap = Double.infinity
        for candidate in candidates {
            let gap = distance(wanted, candidate)
            if best == nil || gap < bestGap {
                best = candidate
                bestGap = gap
            }
        }
        return best
    }

    /// The icon for `team`: the shipped look nearest its colours. A team
    /// the feed gives no colour takes its badge's (`TeamColors.fillHex`),
    /// so every team has one.
    static func look(for team: TeamRef) -> Look? {
        wanted(colorHex: TeamColors.fillHex(for: team), alternateColorHex: team.alternateColorHex)
            .flatMap { nearest(to: $0) }
    }

    /// Whether a colour is a purple: a hue from violet round to magenta,
    /// with enough colour to tell. Navy and royal blue are not; nor pink.
    static func isPurple(_ hex: String) -> Bool {
        guard let color = TeamColors.oklch(hex: hex) else { return false }
        return color.chroma >= 0.05 && (285...335).contains(color.hue)
    }

    /// Whether an icon is refused, as the purple theme is
    /// (`BrandTheme.isRefused`): one on a purple field.
    static func isRefused(_ look: Look) -> Bool {
        isPurple(look.field)
    }

    /// The looks the app ships an icon for, written by
    /// `scripts/app-icon/install.py` from `team-looks.json`.
    static let looks: [Look] = [
        // BEGIN LOOKS (generated: do not edit by hand)
        Look(field: "000000", lanes: "C4CED4"),
        Look(field: "000000", lanes: "C7A36F"),
        Look(field: "000000", lanes: "D61018"),
        Look(field: "000000", lanes: "FD5A1E"),
        Look(field: "000000", lanes: "FFC20E"),
        Look(field: "000000", lanes: "FFFFFF"),
        Look(field: "000D33", lanes: "A3DCE4"),
        Look(field: "001C58", lanes: "FFFFFF"),
        Look(field: "00205B", lanes: "13B5EA"),
        Look(field: "00274C", lanes: "FFCB05"),
        Look(field: "002A5C", lanes: "69BE28"),
        Look(field: "002A5C", lanes: "A7C6ED"),
        Look(field: "002A5C", lanes: "C60C30"),
        Look(field: "003087", lanes: "FE5000"),
        Look(field: "0033A0", lanes: "FFFFFF"),
        Look(field: "003831", lanes: "EFB21E"),
        Look(field: "003C7F", lanes: "C9243F"),
        Look(field: "003DA6", lanes: "C1C5C8"),
        Look(field: "003E7E", lanes: "008752"),
        Look(field: "003E7E", lanes: "FFFFFF"),
        Look(field: "004687", lanes: "7AB2DD"),
        Look(field: "00471B", lanes: "EEE1C6"),
        Look(field: "004B97", lanes: "FFC82D"),
        Look(field: "0051BA", lanes: "E8000D"),
        Look(field: "005737", lanes: "000000"),
        Look(field: "005CA9", lanes: "FFFFFF"),
        Look(field: "0070B9", lanes: "FDB71A"),
        Look(field: "007487", lanes: "D7A22A"),
        Look(field: "0076B6", lanes: "BBBBBB"),
        Look(field: "00788A", lanes: "070707"),
        Look(field: "007AC1", lanes: "EF3B24"),
        Look(field: "008348", lanes: "FFFFFF"),
        Look(field: "0085CA", lanes: "000000"),
        Look(field: "008CA8", lanes: "1D1060"),
        Look(field: "008E97", lanes: "FC4C02"),
        Look(field: "00934B", lanes: "FFF41B"),
        Look(field: "009CDB", lanes: "D51C28"),
        Look(field: "00A3E0", lanes: "000000"),
        Look(field: "00B140", lanes: "000000"),
        Look(field: "00FF00", lanes: "000000"),
        Look(field: "0150B5", lanes: "9CA0A3"),
        Look(field: "016600", lanes: "ECB010"),
        Look(field: "0202FB", lanes: "000000"),
        Look(field: "021018", lanes: "EB0028"),
        Look(field: "0606FA", lanes: "005F60"),
        Look(field: "0606FA", lanes: "FFFFFF"),
        Look(field: "06424D", lanes: "000000"),
        Look(field: "087DC2", lanes: "FFFFFF"),
        Look(field: "0A2240", lanes: "B4975A"),
        Look(field: "0A2343", lanes: "FC4C02"),
        Look(field: "115740", lanes: "FFFFFF"),
        Look(field: "121212", lanes: "A2AAAD"),
        Look(field: "124734", lanes: "AE122A"),
        Look(field: "1D428A", lanes: "F58426"),
        Look(field: "202121", lanes: "898C8F"),
        Look(field: "204E32", lanes: "FFB612"),
        Look(field: "20604E", lanes: "E4B83E"),
        Look(field: "20864C", lanes: "000000"),
        Look(field: "231F20", lanes: "F7B5CD"),
        Look(field: "266092", lanes: "79BC43"),
        Look(field: "29126F", lanes: "000000"),
        Look(field: "292431", lanes: "FFFFFF"),
        Look(field: "2DC84D", lanes: "0033A0"),
        Look(field: "2F241D", lanes: "FFC425"),
        Look(field: "33006F", lanes: "E8D3A2"),
        Look(field: "344043", lanes: "B4975A"),
        Look(field: "3C286E", lanes: "FA4B0A"),
        Look(field: "411E09", lanes: "949300"),
        Look(field: "4495D2", lanes: "001532"),
        Look(field: "472A08", lanes: "FF3C00"),
        Look(field: "4B0058", lanes: "FFFFFF"),
        Look(field: "4E008E", lanes: "79A3DC"),
        Look(field: "5091CD", lanes: "FFD520"),
        Look(field: "50C9F7", lanes: "FFBF00"),
        Look(field: "552583", lanes: "FDB927"),
        Look(field: "582C83", lanes: "FFFFFF"),
        Look(field: "5A1414", lanes: "FFB612"),
        Look(field: "5D76A9", lanes: "12173F"),
        Look(field: "5E0009", lanes: "FFFFFF"),
        Look(field: "660E36", lanes: "000000"),
        Look(field: "697A7C", lanes: "F89E1A"),
        Look(field: "794500", lanes: "FFFFFF"),
        Look(field: "7BAFD4", lanes: "13294B"),
        Look(field: "7CCDEF", lanes: "FF0000"),
        Look(field: "860038", lanes: "005EA3"),
        Look(field: "860038", lanes: "BC945C"),
        Look(field: "862633", lanes: "B1B1B1"),
        Look(field: "86CEBC", lanes: "000000"),
        Look(field: "8C1515", lanes: "FFFFFF"),
        Look(field: "99C5EA", lanes: "000000"),
        Look(field: "A32035", lanes: "DAA900"),
        Look(field: "A71930", lanes: "000000"),
        Look(field: "A7A8AA", lanes: "000000"),
        Look(field: "A7A9AC", lanes: "FFFFFF"),
        Look(field: "A7C6ED", lanes: "0A2240"),
        Look(field: "AB0003", lanes: "11225B"),
        Look(field: "AF5C37", lanes: "FFFFFF"),
        Look(field: "B38FCF", lanes: "000000"),
        Look(field: "BC1515", lanes: "C2C3C0"),
        Look(field: "C20F2F", lanes: "FFFFFF"),
        Look(field: "C5B5F2", lanes: "14002F"),
        Look(field: "C7102E", lanes: "3AB5E8"),
        Look(field: "CE0E2D", lanes: "0C2340"),
        Look(field: "CEB888", lanes: "2C2A29"),
        Look(field: "CEE5EB", lanes: "000000"),
        Look(field: "D3BC8D", lanes: "000000"),
        Look(field: "DA020E", lanes: "4169E1"),
        Look(field: "DD1A32", lanes: "000000"),
        Look(field: "E20520", lanes: "003399"),
        Look(field: "E30526", lanes: "FFFFFF"),
        Look(field: "E31837", lanes: "FFB612"),
        Look(field: "E51937", lanes: "002D62"),
        Look(field: "EB172B", lanes: "FFB6C1"),
        Look(field: "ECE83A", lanes: "1F1646"),
        Look(field: "F28800", lanes: "FFFFFF"),
        Look(field: "F47423", lanes: "035131"),
        Look(field: "F89728", lanes: "00843D"),
        Look(field: "FB4F14", lanes: "000000"),
        Look(field: "FDBA31", lanes: "002D62"),
        Look(field: "FF5049", lanes: "0D2032"),
        Look(field: "FF6900", lanes: "8AB7E9"),
        Look(field: "FF6B00", lanes: "101820"),
        Look(field: "FFC229", lanes: "0E1016"),
        Look(field: "FFC627", lanes: "8C1D40"),
        Look(field: "FFFF00", lanes: "6CACE4"),
        Look(field: "FFFFFF", lanes: "0B1426"),
        Look(field: "FFFFFF", lanes: "3B6C1A"),
        Look(field: "FFFFFF", lanes: "CC0000"),
        // END LOOKS
    ]
}
