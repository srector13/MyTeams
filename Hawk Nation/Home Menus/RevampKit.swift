//
//  RevampKit.swift
//  myTeams
//
//  Created by Stephen Rector on 12/31/26.
//  Copyright © 2026 Stephen Rector. All rights reserved.
//

import SwiftUI

// The shared pieces every screen is built from, so each one looks like
// Home: section headers that sit on the page, the hero and its light, the
// glass chrome that floats on it, and the rows, cards and tiles beneath.
//
// Model-free: each takes plain values, colours as the feeds' hex strings,
// and slots for the crests and headshots the screens already know how to
// load. The tokens and colour arithmetic they draw with are in
// `Theme.swift` and `TeamLogo.swift`, which the widget shares; these views
// are the app's alone.

// MARK: - Link colour

extension BrandTheme {
    /// The theme's accent in each appearance, which the link colour is
    /// clamped from (`Theme.Palette.linkHex`). Classic's is the asset
    /// catalog's `AccentColor`.
    var linkAccent: Theme.Palette.LinkAccent {
        guard let light = accentLightHex, let dark = accentDarkHex else { return .classic }
        return Theme.Palette.LinkAccent(lightHex: light, darkHex: dark)
    }
}

/// The colour of a link, in the reader's brand theme: the theme's accent,
/// deepened or lifted until it reads at 4.5:1 on what it sits on (7:1 under
/// Increase Contrast). A style rather than a colour, so it follows the
/// theme, the appearance and the contrast setting where it is drawn. Use
/// through `Theme.Palette.link`.
struct ThemeLinkStyle: ShapeStyle {
    var surface: Theme.Palette.LinkSurface

    init(surface: Theme.Palette.LinkSurface = .page) {
        self.surface = surface
    }

    func resolve(in environment: EnvironmentValues) -> Color {
        Color(hexString: Theme.Palette.linkHex(
            accent: environment.brandTheme.linkAccent,
            scheme: environment.colorScheme,
            contrast: environment.colorSchemeContrast,
            surface: surface
        ))
    }
}

extension Theme.Palette {
    /// A link on the page or on a content card: "See All", "Edit", a
    /// row's "More". `.foregroundStyle(Theme.Palette.link)`.
    static var link: ThemeLinkStyle { ThemeLinkStyle(surface: .page) }
    /// A link on an inset block nested in a card, which in dark mode needs
    /// a paler colour to read.
    static var linkOnInset: ThemeLinkStyle { ThemeLinkStyle(surface: .inset) }
}

// MARK: - Shared helpers

extension View {
    /// `accessibilityIdentifier(_:)` where there is one to set.
    @ViewBuilder
    func optionalAccessibilityIdentifier(_ identifier: String?) -> some View {
        if let identifier {
            accessibilityIdentifier(identifier)
        } else {
            self
        }
    }
}

/// How a row or card is read out: under the label it was given, or its
/// own text as one element. A button keeps its own element and trait.
private struct KitAccessibility: ViewModifier {
    let label: String?
    let isButton: Bool

    @ViewBuilder
    func body(content: Content) -> some View {
        if let label {
            if isButton {
                content
                    .accessibilityLabel(label)
            } else {
                content
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(label)
            }
        } else if isButton {
            content
        } else {
            content
                .accessibilityElement(children: .combine)
        }
    }
}

/// A row or card that is a plain button when it has an action and plain
/// content when it has none, with its label and identifier either way.
private struct KitTappable<Content: View>: View {
    let action: (@MainActor () -> Void)?
    let label: String?
    let identifier: String?
    let content: Content

    init(
        action: (@MainActor () -> Void)?,
        label: String?,
        identifier: String?,
        @ViewBuilder content: () -> Content
    ) {
        self.action = action
        self.label = label
        self.identifier = identifier
        self.content = content()
    }

    var body: some View {
        Group {
            if let action {
                Button(action: action) {
                    content
                }
                .buttonStyle(.plain)
                .modifier(KitAccessibility(label: label, isButton: true))
            } else {
                content
                    .modifier(KitAccessibility(label: label, isButton: false))
            }
        }
        .optionalAccessibilityIdentifier(identifier)
    }
}

// MARK: - Section headers

/// A section's heading, on the page above its card: the title in primary
/// ink with at most one accessory trailing it (a `HeaderLink`, or a small
/// opaque control). One 44 pt row, a header to VoiceOver. At accessibility
/// text sizes the accessory moves under the title.
///
/// Leave `Theme.Layout.headerToContent` between it and the section's
/// content. Replaces `SectionHeader` inside cards.
struct PageSectionHeader<Accessory: View>: View {
    let title: String
    let accessory: Accessory

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    init(_ title: String, @ViewBuilder accessory: () -> Accessory) {
        self.title = title
        self.accessory = accessory()
    }

    var body: some View {
        let layout = dynamicTypeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 0))
            : AnyLayout(HStackLayout(alignment: .center, spacing: Theme.Grid.x1))
        layout {
            Text(title)
                .font(Theme.Typography.sectionTitle)
                .foregroundStyle(Color.primary)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityAddTraits(.isHeader)
            accessory
        }
        .frame(minHeight: Theme.Layout.headerHeight)
    }
}

extension PageSectionHeader where Accessory == EmptyView {
    init(_ title: String) {
        self.init(title) { EmptyView() }
    }
}

/// The one way a header offers more: a text button in the link colour,
/// with a chevron when it leads somewhere ("See All", "All 11") and none
/// when it acts in place ("Edit"). At least 44 pt tall. Replaces
/// `SeeAllLink` and the glass "Edit" capsule.
struct HeaderLink: View {
    let title: String
    let showsChevron: Bool
    let surface: Theme.Palette.LinkSurface
    let identifier: String?
    let action: @MainActor () -> Void

    init(
        _ title: String,
        showsChevron: Bool = true,
        surface: Theme.Palette.LinkSurface = .page,
        identifier: String? = nil,
        action: @escaping @MainActor () -> Void
    ) {
        self.title = title
        self.showsChevron = showsChevron
        self.surface = surface
        self.identifier = identifier
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: Theme.Grid.half) {
                Text(title)
                if showsChevron {
                    Image(systemName: "chevron.forward")
                        .font(.footnote.weight(.semibold))
                        .imageScale(.small)
                        .accessibilityHidden(true)
                }
            }
            .font(Theme.Typography.headerLink)
            .foregroundStyle(ThemeLinkStyle(surface: surface))
            .frame(minHeight: Theme.Layout.minimumHitTarget)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .optionalAccessibilityIdentifier(identifier)
    }
}

/// The label of a small opaque control in a section's header, such as a
/// scope menu ("Today"): the link colour on a capsule in the card's
/// surface, 32 pt tall in a 44 pt touch target. Give it to a `Menu` or a
/// `Button` as its label; never glass, which is for chrome.
struct HeaderControlLabel: View {
    let title: String
    let systemImage: String?

    init(_ title: String, systemImage: String? = "chevron.up.chevron.down") {
        self.title = title
        self.systemImage = systemImage
    }

    var body: some View {
        HStack(spacing: Theme.Grid.half) {
            Text(title)
            if let systemImage {
                Image(systemName: systemImage)
                    .font(.footnote.weight(.semibold))
                    .imageScale(.small)
                    .accessibilityHidden(true)
            }
        }
        .font(Theme.Typography.headerLink)
        .foregroundStyle(Theme.Palette.link)
        .lineLimit(1)
        .padding(.horizontal, Theme.Grid.x2)
        .frame(minHeight: Theme.Layout.Control.pill)
        .background(Theme.Surface.contentCard, in: Capsule())
        .frame(minHeight: Theme.Layout.minimumHitTarget)
        .contentShape(.rect)
    }
}

/// A sub-group's label inside a section: its name in sentence case, a
/// quieter detail after it ("NFL · 3 live") and at most one accessory
/// trailing. One 44 pt row, a header to VoiceOver.
struct GroupHeader<Accessory: View>: View {
    let title: String
    let detail: String?
    let accessory: Accessory

    init(_ title: String, detail: String? = nil, @ViewBuilder accessory: () -> Accessory) {
        self.title = title
        self.detail = detail
        self.accessory = accessory()
    }

    var body: some View {
        HStack(alignment: .center, spacing: Theme.Grid.x1) {
            HStack(alignment: .firstTextBaseline, spacing: Theme.Grid.half) {
                Text(title)
                    .font(Theme.Typography.groupLabel)
                    .foregroundStyle(Color.primary)
                if let detail {
                    Text(verbatim: "· \(detail)")
                        .font(Theme.Typography.row)
                        .foregroundStyle(Theme.Palette.metadata)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)
            accessory
        }
        .frame(minHeight: Theme.Layout.headerHeight)
    }
}

extension GroupHeader where Accessory == EmptyView {
    init(_ title: String, detail: String? = nil) {
        self.init(title, detail: detail) { EmptyView() }
    }
}

// MARK: - Hero palette

extension EnvironmentValues {
    /// The colours of the hero the view sits on (`View.heroPalette(_:)`),
    /// which the hero's own pieces draw in: `HeroEyebrow`, `HeroFigure`,
    /// `HeroScore`, `HeroCTA` and `HeroChip`.
    @Entry var heroPalette: Theme.HeroPalette = Theme.HeroPalette(
        fillHex: Theme.HeroPalette.neutralFillHex,
        scheme: .dark
    )

    /// The width a `HeroChipRail` gives each of its chips once they
    /// scroll; `nil` shares the rail's width equally.
    @Entry var heroChipWidth: CGFloat? = nil
}

extension View {
    /// Draws everything in the view as a hero's content: its text in the
    /// palette's ink, and the hero's pieces in the palette's colours.
    /// Build the palette once per hero, from the team's fill, the colour
    /// scheme and `AdaptiveSettings.ambientIntensity`, and hand the same
    /// one to `HeroBackdrop`.
    func heroPalette(_ palette: Theme.HeroPalette) -> some View {
        environment(\.heroPalette, palette)
            .foregroundStyle(palette.ink)
    }

    /// Secondary text on a hero (a meta line, the opponent's name): the
    /// hero's ink at the opacity that still reads on it, which on a red
    /// is full strength.
    func heroSecondaryInk() -> some View {
        modifier(HeroSecondaryInk())
    }
}

private struct HeroSecondaryInk: ViewModifier {
    @Environment(\.heroPalette) private var palette

    func body(content: Content) -> some View {
        content
            .foregroundStyle(palette.secondaryInk)
    }
}

// MARK: - Hero backdrop

/// The light behind a hero: the team's colour deepening to its foot, with
/// the opponent's colour glowing behind its crest where the palette has
/// one, kept apart from the team's by a dark neutral so the two hues never
/// blend into a third. In dark mode it fades on into the page's colour, so
/// there is no seam. Flat (one fill, no glow, no watermark) under Reduce
/// Transparency and Increase Contrast.
///
/// Gradients only: cheap enough to sit behind a scrolling page. Frame it
/// to the hero, from the top of the screen to the hero's foot (the glow's
/// place is a fraction of that frame), and extend it under the bars.
struct HeroBackdrop<Watermark: View>: View {
    let palette: Theme.HeroPalette
    /// The side of the hero the opponent's crest, and so its glow, is on.
    let glowEdge: HorizontalEdge
    /// The glow's centre in the backdrop's frame, 0 to 1 each way from its
    /// top leading corner; just past the edge by default.
    let glowAnchor: UnitPoint?
    let watermark: Watermark

    @Environment(\.layoutDirection) private var layoutDirection

    init(
        palette: Theme.HeroPalette,
        glowEdge: HorizontalEdge = .trailing,
        glowAnchor: UnitPoint? = nil,
        @ViewBuilder watermark: () -> Watermark
    ) {
        self.palette = palette
        self.glowEdge = glowEdge
        self.glowAnchor = glowAnchor
        self.watermark = watermark()
    }

    /// Where the glow is centred, left to right as the screen is.
    private var anchor: UnitPoint {
        let leading = glowAnchor ?? (glowEdge == .leading ? UnitPoint(x: -0.08, y: 0.3) : UnitPoint(x: 1.04, y: 0.3))
        return layoutDirection == .rightToLeft ? UnitPoint(x: 1 - leading.x, y: leading.y) : leading
    }

    private var baseStops: [Gradient.Stop] {
        if palette.isFlat {
            return [
                Gradient.Stop(color: palette.fill, location: 0),
                Gradient.Stop(color: palette.fill, location: 1),
            ]
        }
        if palette.isDark {
            return [
                Gradient.Stop(color: palette.fill, location: 0),
                Gradient.Stop(color: palette.foot, location: 0.62),
                Gradient.Stop(color: palette.pageTop, location: 1),
            ]
        }
        return [
            Gradient.Stop(color: palette.fill, location: 0),
            Gradient.Stop(color: palette.foot, location: 1),
        ]
    }

    var body: some View {
        ZStack {
            LinearGradient(stops: baseStops, startPoint: .top, endPoint: .bottom)
            if let glowHex = palette.opponentGlowHex {
                HeroOpponentLight(glowHex: glowHex, strength: palette.opponentGlowStrength, anchor: anchor)
            }
            if !palette.isFlat {
                watermark
            }
        }
        .accessibilityHidden(true)
    }
}

extension HeroBackdrop where Watermark == EmptyView {
    init(palette: Theme.HeroPalette, glowEdge: HorizontalEdge = .trailing, glowAnchor: UnitPoint? = nil) {
        self.init(palette: palette, glowEdge: glowEdge, glowAnchor: glowAnchor) { EmptyView() }
    }
}

/// The opponent's glow on a two-team hero: a dark neutral veil, wider than
/// the glow, and the opponent's colour over it, both fading out from
/// `anchor`.
private struct HeroOpponentLight: View {
    let glowHex: String
    let strength: Double
    let anchor: UnitPoint

    /// The veil between the two teams' colours: a near-black with a trace
    /// of warmth, so it reads as shadow, not as a third colour.
    private static let veilHex = "10060A"

    private var veilStops: [Gradient.Stop] {
        [
            Gradient.Stop(color: Color(hexString: Self.veilHex, opacity: 0.62), location: 0),
            Gradient.Stop(color: Color(hexString: Self.veilHex, opacity: 0.44), location: 0.45),
            Gradient.Stop(color: Color(hexString: Self.veilHex, opacity: 0), location: 0.8),
        ]
    }

    private var glowStops: [Gradient.Stop] {
        [
            Gradient.Stop(color: Color(hexString: glowHex, opacity: 0.96 * strength), location: 0),
            Gradient.Stop(color: Color(hexString: glowHex, opacity: 0.82 * strength), location: 0.34),
            Gradient.Stop(color: Color(hexString: glowHex, opacity: 0), location: 0.72),
        ]
    }

    var body: some View {
        GeometryReader { proxy in
            let size: CGSize = proxy.size
            let centre = CGPoint(x: anchor.x * size.width, y: anchor.y * size.height)
            let scale = CGFloat(Theme.Ambient.opponentGlowScale(strength: strength))
            ZStack {
                EllipticalGradient(stops: veilStops)
                    .frame(width: size.width * 2.4, height: size.height * 1.72)
                    .position(centre)
                EllipticalGradient(stops: glowStops)
                    .frame(width: size.width * 1.56 * scale, height: size.height * 1.12 * scale)
                    .position(centre)
            }
        }
        .clipped()
    }
}

// MARK: - Ambient page

/// The page's background under a hero, or on a screen with none: the
/// hero's light spilling onto the page and fading into the neutral grouped
/// ground within `Theme.Ambient.fieldDepth`. Cards on it stay opaque. The
/// plain grouped page under Reduce Transparency; paler under Increase
/// Contrast.
///
/// Don't set small grey text straight on the first
/// `Theme.Ambient.glowDepth` of a light page, where the tint is strongest:
/// primary text and links read there, the metadata grey does not.
struct AmbientPage: View {
    /// Whose light the page takes.
    enum Field: Equatable, Sendable {
        /// The team whose hero is above the page, by its fill
        /// (`TeamColors.fillHex(for:)`).
        case team(fillHex: String)
        /// The reader's brand theme, for a screen with no hero (Search,
        /// Settings): shallower and fainter.
        case theme
        /// No light: the grouped page.
        case neutral
    }

    let field: Field
    /// Whether the page rises over a hero, which in light mode rounds its
    /// top corners (`Theme.Radius.risingPageShape(scheme:)`).
    let rises: Bool

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.brandTheme) private var brandTheme

    private var settings = AdaptiveSettings()

    init(_ field: Field, rises: Bool = true) {
        self.field = field
        self.rises = rises
    }

    private var fieldStops: [Gradient.Stop] {
        let intensity = settings.ambientIntensity
        let ground = Theme.Surface.content
        guard intensity > 0 else { return [] }
        switch field {
        case .neutral:
            return []
        case .team(let fillHex):
            let page = Color(hexString: Theme.Ambient.pageField(fill: fillHex, scheme: colorScheme, intensity: intensity))
            if colorScheme == .dark {
                return [
                    Gradient.Stop(color: page, location: 0),
                    Gradient.Stop(color: ground, location: 1),
                ]
            }
            let glow = Color(hexString: Theme.Ambient.topGlow(fill: fillHex, scheme: colorScheme, intensity: intensity))
            return [
                Gradient.Stop(color: glow, location: 0),
                Gradient.Stop(color: page, location: Theme.Ambient.glowDepth / Theme.Ambient.fieldDepth),
                Gradient.Stop(color: ground, location: 1),
            ]
        case .theme:
            let accent = brandTheme.linkAccent
            let accentHex = colorScheme == .dark ? accent.darkHex : accent.lightHex
            let tint = Color(hexString: Theme.Ambient.themeField(accent: accentHex, scheme: colorScheme, intensity: intensity))
            return [
                Gradient.Stop(color: tint, location: 0),
                Gradient.Stop(color: ground, location: 1),
            ]
        }
    }

    private var depth: CGFloat {
        field == .theme ? Theme.Ambient.themeFieldDepth : Theme.Ambient.fieldDepth
    }

    private var shape: UnevenRoundedRectangle {
        rises ? Theme.Radius.risingPageShape(scheme: colorScheme) : Theme.Radius.risingPageShape(scheme: .dark)
    }

    var body: some View {
        let stops = fieldStops
        // The field lies over the ground, so a page shorter than the
        // field is deep is still only as tall as the page.
        Theme.Surface.content
            .overlay(alignment: .top) {
                if !stops.isEmpty {
                    LinearGradient(stops: stops, startPoint: .top, endPoint: .bottom)
                        .frame(height: depth)
                }
            }
            .clipShape(shape)
            .accessibilityHidden(true)
    }
}

extension View {
    /// The background of a page that rises over a team's hero: the team's
    /// light fading into the grouped ground, with the page's rounded top
    /// in light mode. `nil` is the plain grouped page. Replaces
    /// `.background(Theme.Surface.content, in: Theme.Radius.pageShape)`.
    func ambientPage(fillHex: String?) -> some View {
        background {
            if let fillHex {
                AmbientPage(.team(fillHex: fillHex))
            } else {
                AmbientPage(.neutral)
            }
        }
    }

    /// The background of a screen with no hero (Search, Settings): the
    /// brand theme's faint field at its top, behind the bars too. On a
    /// `List` or `Form`, hide its own background first
    /// (`.scrollContentBackground(.hidden)`).
    func themeAmbientPage() -> some View {
        background {
            AmbientPage(.theme, rises: false)
                .ignoresSafeArea()
        }
    }
}

// MARK: - Glass chrome

/// The kinds of glass a floating control is made of. Glass is for chrome
/// only: bar buttons, a hero's chips, a sheet's close and share. Never
/// cards, rows, tiles or controls inside the page.
enum ChromeStyle: Equatable, Sendable {
    /// Over ordinary content: a collapsed bar's items. Plain glass, the
    /// glyph in primary ink.
    case bar
    /// Over a team colour: glass tinted with the fill a quarter of the way
    /// to black (`Theme.Ambient.chipTint`), the glyph in the ink that
    /// reads on that. `fillHex` is the hero's fill as drawn
    /// (`Theme.HeroPalette.fillHex`).
    case onTeam(fillHex: String)
    /// Over a photo: clear glass, the glyph in white. Keep a scrim of 0.3
    /// black or more under it.
    case overMedia
}

extension View {
    /// Glass for a floating control, in `shape`, by where it floats
    /// (`ChromeStyle`), with its glyph's ink set to match. Under Reduce
    /// Transparency `.bar` and `.onTeam` are opaque; under Increase
    /// Contrast each gains a 1 pt rim in its ink. Group neighbours in a
    /// `GlassEffectContainer(spacing: Theme.Layout.groupGap)`.
    func chromeGlass<S: Shape>(_ style: ChromeStyle, in shape: S, interactive: Bool = true) -> some View {
        modifier(ChromeGlass(style: style, shape: shape, interactive: interactive))
    }
}

private struct ChromeGlass<S: Shape>: ViewModifier {
    let style: ChromeStyle
    let shape: S
    let interactive: Bool

    private var settings = AdaptiveSettings()

    init(style: ChromeStyle, shape: S, interactive: Bool) {
        self.style = style
        self.shape = shape
        self.interactive = interactive
    }

    /// The glass's tint over a team colour; `nil` elsewhere.
    private var tintHex: String? {
        if case .onTeam(let fillHex) = style {
            return Theme.Ambient.chipTint(fill: fillHex)
        }
        return nil
    }

    private var ink: Color {
        switch style {
        case .bar:
            return Color.primary
        case .onTeam:
            return Color(hexString: TeamColors.inkHex(on: tintHex ?? ""))
        case .overMedia:
            return Color.white
        }
    }

    /// What stands in for the glass under Reduce Transparency; `nil`
    /// leaves it to the system's own frosted glass.
    private var opaqueFill: Color? {
        switch style {
        case .bar:
            return Theme.Surface.contentCard
        case .onTeam:
            return tintHex.map { Color(hexString: $0) }
        case .overMedia:
            return nil
        }
    }

    private var glass: Glass {
        var glass: Glass = Glass.regular
        if case .overMedia = style, !settings.reduceTransparency {
            glass = Glass.clear
        }
        if let tintHex {
            glass = glass.tint(Color(hexString: tintHex))
        }
        return interactive ? glass.interactive() : glass
    }

    func body(content: Content) -> some View {
        let rim = Theme.chromeStrokeOpacity(contrast: settings.contrast)
        return Group {
            if settings.reduceTransparency, let opaqueFill {
                content
                    .background(opaqueFill, in: shape)
            } else {
                content
                    .glassEffect(glass, in: shape)
            }
        }
        .foregroundStyle(ink)
        .overlay {
            if rim > 0 {
                shape
                    .stroke(ink.opacity(rim), lineWidth: 1)
                    .allowsHitTesting(false)
            }
        }
    }
}

/// A round glass button with one symbol: the gear over a hero, a sheet's
/// share, a bar's back. 44 pt across, growing with the text. `label` is
/// what VoiceOver says.
struct ChromeButton: View {
    let systemImage: String
    let label: String
    let style: ChromeStyle
    let identifier: String?
    let action: @MainActor () -> Void

    @ScaledMetric(relativeTo: .body) private var diameter: CGFloat = Theme.Layout.Control.prominent

    init(
        systemImage: String,
        label: String,
        style: ChromeStyle,
        identifier: String? = nil,
        action: @escaping @MainActor () -> Void
    ) {
        self.systemImage = systemImage
        self.label = label
        self.style = style
        self.identifier = identifier
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.body.weight(.semibold))
                .frame(width: diameter, height: diameter)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .chromeGlass(style, in: Circle())
        .accessibilityLabel(label)
        .optionalAccessibilityIdentifier(identifier)
    }
}

// MARK: - Hero button

/// A hero's one button: an opaque capsule in the hero's ink (white on
/// every dark team colour) with its label in the team colour, 44 pt tall.
/// The only prominent control on a hero; everything else there is glass
/// or text. Opaque, so it needs no Reduce Transparency fallback. Reads its
/// colours from `View.heroPalette(_:)`.
struct HeroCTA: View {
    let title: String
    let showsChevron: Bool
    let identifier: String?
    let action: @MainActor () -> Void

    @Environment(\.heroPalette) private var palette

    init(
        _ title: String,
        showsChevron: Bool = true,
        identifier: String? = nil,
        action: @escaping @MainActor () -> Void
    ) {
        self.title = title
        self.showsChevron = showsChevron
        self.identifier = identifier
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: Theme.Grid.x1) {
                Text(title)
                if showsChevron {
                    Image(systemName: "chevron.forward")
                        .font(.footnote.weight(.bold))
                        .accessibilityHidden(true)
                }
            }
            .font(Theme.Typography.action)
            .lineLimit(1)
            .foregroundStyle(palette.buttonLabel)
            .padding(.horizontal, Theme.Grid.x3)
            .frame(minHeight: Theme.Layout.Control.prominent)
            .background(palette.button, in: Capsule())
            .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .optionalAccessibilityIdentifier(identifier)
    }
}

// MARK: - Hero chips

/// One chip of the rail across a hero's foot: a crest over two short
/// lines ("Tomorrow" over "12:20 AM"), which shows that team's game in
/// the hero. Dark glass tinted with the team colour; the selected chip is
/// a step lighter with a rim in its ink, and carries the selected trait.
/// Opaque under Reduce Transparency. Its text says nothing of whose it is,
/// so give VoiceOver the whole of it in `accessibilityLabel` ("Chiefs,
/// tomorrow 12:20 AM").
///
/// `crest` is handed the side to draw the crest at.
struct HeroChip<Crest: View>: View {
    let title: String
    let subtitle: String?
    let isSelected: Bool
    /// What VoiceOver says: the team and its game.
    let spokenLabel: String
    let identifier: String?
    let action: @MainActor () -> Void
    let crest: @MainActor (CGFloat) -> Crest

    @Environment(\.heroPalette) private var palette
    @Environment(\.heroChipWidth) private var chipWidth
    @ScaledMetric(relativeTo: .footnote) private var crestSize: CGFloat = 28
    @ScaledMetric(relativeTo: .footnote) private var minHeight: CGFloat = 80

    init(
        title: String,
        subtitle: String? = nil,
        isSelected: Bool,
        accessibilityLabel: String,
        identifier: String? = nil,
        action: @escaping @MainActor () -> Void,
        @ViewBuilder crest: @escaping @MainActor (CGFloat) -> Crest
    ) {
        self.title = title
        self.subtitle = subtitle
        self.isSelected = isSelected
        self.spokenLabel = accessibilityLabel
        self.identifier = identifier
        self.action = action
        self.crest = crest
    }

    private var lines: some View {
        VStack(spacing: 0) {
            Text(title)
                .font(Theme.Typography.metadata.weight(.semibold))
            if let subtitle {
                Text(subtitle)
                    .font(.caption2)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.85)
    }

    var body: some View {
        Button(action: action) {
            VStack(spacing: Theme.Grid.half) {
                crest(crestSize)
                    .frame(width: crestSize, height: crestSize)
                lines
            }
            .foregroundStyle(palette.chipInk)
            .padding(.horizontal, Theme.Grid.half)
            .padding(.vertical, Theme.Grid.x1)
            .frame(minWidth: chipWidth, maxWidth: chipWidth ?? .infinity, minHeight: minHeight)
            .contentShape(Theme.Radius.innerShape)
        }
        .buttonStyle(.plain)
        .heroChipSurface(isSelected: isSelected)
        .accessibilityLabel(spokenLabel)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .optionalAccessibilityIdentifier(identifier)
    }
}

/// A hero chip's glass: tinted with the hero's darkened fill, or a step
/// towards its ink when selected, which also gets the rim. An opaque fill
/// of the same colour under Reduce Transparency; every chip rimmed under
/// Increase Contrast.
private struct HeroChipSurface: ViewModifier {
    let isSelected: Bool
    let interactive: Bool

    @Environment(\.heroPalette) private var palette

    private var settings = AdaptiveSettings()

    init(isSelected: Bool, interactive: Bool) {
        self.isSelected = isSelected
        self.interactive = interactive
    }

    private func glass(tint: Color) -> Glass {
        let glass = Glass.regular.tint(tint)
        return interactive ? glass.interactive() : glass
    }

    func body(content: Content) -> some View {
        let shape = Theme.Radius.innerShape
        let tint: Color = isSelected ? palette.chipSelected : palette.chipTint
        let rim: Double = isSelected ? 1 : Theme.chromeStrokeOpacity(contrast: settings.contrast)
        let rimWidth: CGFloat = isSelected ? 1.5 : 1
        return Group {
            if settings.reduceTransparency {
                content
                    .background(tint, in: shape)
            } else {
                content
                    .glassEffect(glass(tint: tint), in: shape)
            }
        }
        .overlay {
            if rim > 0 {
                shape
                    .strokeBorder(palette.chipInk.opacity(rim), lineWidth: rimWidth)
                    .allowsHitTesting(false)
            }
        }
    }
}

extension View {
    /// The glass a hero chip is made of (radius 16, tinted with the hero's
    /// darkened fill), for a chip with content of its own: a team page's
    /// next-game row, a player's key numbers. Draw the content in
    /// `heroPalette.chipInk`. `interactive` is for chips that are buttons.
    func heroChipSurface(isSelected: Bool = false, interactive: Bool = true) -> some View {
        modifier(HeroChipSurface(isSelected: isSelected, interactive: interactive))
    }
}

/// A key number on a hero, as a chip: the figure over its label ("13.5"
/// over "PPG"), on the hero chips' glass. It fills the width it is given,
/// so a row of them shares it equally. One element to VoiceOver.
struct HeroStatChip: View {
    let figure: String
    let label: String

    @Environment(\.heroPalette) private var palette
    @ScaledMetric(relativeTo: .title2) private var minHeight: CGFloat = Theme.Layout.Row.double

    init(figure: String, label: String) {
        self.figure = figure
        self.label = label
    }

    var body: some View {
        VStack(spacing: 0) {
            Text(figure)
                .font(Theme.Typography.figure)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(label)
                .font(Theme.Typography.label)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
        }
        .foregroundStyle(palette.chipInk)
        .padding(.horizontal, Theme.Grid.half)
        .padding(.vertical, Theme.Grid.x1)
        .frame(maxWidth: .infinity, minHeight: minHeight)
        .heroChipSurface(interactive: false)
        .accessibilityElement(children: .combine)
    }
}

/// The most chips a rail shares its width between; more than this scroll.
private let heroChipFittingCount = 4

/// The row of chips across a hero's foot, one per followed team, in one
/// glass container so neighbours share a sampling pass. Up to four share
/// the width equally; more scroll sideways at a fixed width, the next one
/// peeking. Place it full-bleed in the hero: it keeps `margin` at each
/// side itself, so scrolling chips run off the screen's edge.
struct HeroChipRail<Content: View>: View {
    /// How many chips `content` holds.
    let count: Int
    let margin: CGFloat
    let content: Content

    @ScaledMetric(relativeTo: .footnote) private var scrollingChipWidth: CGFloat = 84

    init(
        count: Int,
        margin: CGFloat = Theme.Layout.compactScreenMargin,
        @ViewBuilder content: () -> Content
    ) {
        self.count = count
        self.margin = margin
        self.content = content()
    }

    private var chips: some View {
        HStack(spacing: Theme.Layout.groupGap) {
            content
        }
    }

    var body: some View {
        GlassEffectContainer(spacing: Theme.Layout.groupGap) {
            if count > heroChipFittingCount {
                ScrollView(.horizontal) {
                    chips
                        .environment(\.heroChipWidth, scrollingChipWidth)
                }
                .contentMargins(.horizontal, margin, for: .scrollContent)
                .scrollIndicators(.hidden)
            } else {
                chips
                    .padding(.horizontal, margin)
            }
        }
    }
}

// MARK: - Hero text

/// The kicker over a hero ("Next up · NFL Week 7", "Final · MLS"): an
/// eyebrow in the hero's secondary ink, with a dot in front while the game
/// is live. The word says "Live" too: never the dot alone. A header to
/// VoiceOver.
struct HeroEyebrow: View {
    let text: String
    let isLive: Bool

    @Environment(\.heroPalette) private var palette
    @ScaledMetric(relativeTo: .caption) private var dotSize: CGFloat = 8

    init(_ text: String, isLive: Bool = false) {
        self.text = text
        self.isLive = isLive
    }

    var body: some View {
        HStack(spacing: Theme.Grid.x1) {
            if isLive {
                // In the hero's ink: a red dot would vanish on a red hero.
                Circle()
                    .fill(palette.ink)
                    .frame(width: dotSize, height: dotSize)
                    .accessibilityHidden(true)
            }
            Text(text)
                .multilineTextAlignment(.center)
        }
        .eyebrowStyle()
        .foregroundStyle(palette.secondaryInk)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }
}

/// A hero's figure: a countdown's number over its unit ("2" over "HRS"),
/// a record, a word ("Starting"). The display role, in the hero's ink; one
/// line. Digits shrink to fit a narrow hero; a word never does. `size` is
/// 56 unless a wider hero asks for more.
struct HeroFigure: View {
    let value: String
    let unit: String?
    /// The figure's size at the default text size.
    let size: CGFloat

    @Environment(\.heroPalette) private var palette

    init(_ value: String, unit: String? = nil, size: CGFloat = Theme.Typography.displaySize) {
        self.value = value
        self.unit = unit
        self.size = size
    }

    /// Whether the figure may shrink to fit: only when it has no letters.
    private var shrinks: Bool {
        !value.contains(where: \.isLetter)
    }

    var body: some View {
        VStack(spacing: 0) {
            Text(value)
                .displayFont(size)
                .foregroundStyle(palette.ink)
                .lineLimit(1)
                .minimumScaleFactor(shrinks ? 0.5 : 1)
            if let unit {
                Text(unit)
                    .eyebrowStyle()
                    .foregroundStyle(palette.secondaryInk)
                    .lineLimit(1)
            }
        }
    }
}

/// A hero's score, away side first: both figures in the display role with
/// an en dash between, as one line that shrinks as one. The side behind
/// (or beaten) is lighter in weight and in the hero's secondary ink; with
/// no `leader`, both are full strength. Give the matchup its spoken label
/// where the two sides' names are.
struct HeroScore: View {
    let away: String
    let home: String
    /// The side ahead, or that won; `nil` while level.
    let leader: MatchupSide?
    /// The figures' size at the default text size.
    let size: CGFloat

    @Environment(\.heroPalette) private var palette

    init(away: String, home: String, leader: MatchupSide? = nil, size: CGFloat = Theme.Typography.displaySize) {
        self.away = away
        self.home = home
        self.leader = leader
        self.size = size
    }

    private func figure(_ score: String, side: MatchupSide) -> Text {
        if let leader, leader != side {
            return Text(score)
                .fontWeight(.semibold)
                .foregroundStyle(palette.secondaryInk)
        }
        return Text(score)
            .foregroundStyle(palette.ink)
    }

    private var line: Text {
        let awayText: Text = figure(away, side: .away)
        let homeText: Text = figure(home, side: .home)
        let dash: Text = Text(verbatim: " – ")
            .fontWeight(.regular)
            .foregroundStyle(palette.secondaryInk)
        return Text("\(awayText)\(dash)\(homeText)")
    }

    var body: some View {
        line
            .displayFont(size)
            .lineLimit(1)
            .minimumScaleFactor(0.5)
    }
}

// MARK: - Live and form

/// The dot that marks a live game: 8 pt, red unless given the ink of the
/// colour it sits on. Decorative; the word "Live" goes beside it.
struct LiveDot: View {
    let color: Color

    @ScaledMetric(relativeTo: .caption) private var size: CGFloat = 8

    init(color: Color = .red) {
        self.color = color
    }

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}

/// A live game's status line on a card: the dot, "Live" in primary ink and
/// where the game is ("3rd 7:21") in the metadata grey. One element to
/// VoiceOver.
struct LiveBadge: View {
    let detail: String?

    init(detail: String? = nil) {
        self.detail = detail
    }

    var body: some View {
        HStack(spacing: Theme.Grid.half) {
            LiveDot()
            Text("Live")
                .foregroundStyle(Color.primary)
            if let detail {
                Text(verbatim: "· \(detail)")
                    .fontWeight(.regular)
                    .monospacedDigit()
                    .foregroundStyle(Theme.Palette.metadata)
            }
        }
        .font(Theme.Typography.label)
        .lineLimit(1)
        .accessibilityElement(children: .combine)
    }
}

/// A form guide on a team colour: the last few results as lettered
/// circles, oldest first, a win solid in the ink with its letter cut out
/// in the fill, the others quieter (`FormCapsule`). One element to
/// VoiceOver, read as `accessibilityLabel`.
struct FormDots: View {
    let outcomes: [Record.Outcome]
    /// The text colour of what the guide sits on.
    let ink: Color
    /// The colour behind the guide.
    let fill: Color
    /// What VoiceOver says: the results in words.
    let spokenLabel: String

    init(outcomes: [Record.Outcome], ink: Color, fill: Color, accessibilityLabel: String) {
        self.outcomes = outcomes
        self.ink = ink
        self.fill = fill
        self.spokenLabel = accessibilityLabel
    }

    var body: some View {
        HStack(spacing: Theme.Grid.half) {
            ForEach(Array(outcomes.enumerated()), id: \.offset) { _, outcome in
                FormCapsule(outcome: outcome, ink: ink, fill: fill)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(spokenLabel)
    }
}

// MARK: - Matchups

/// Which side of a matchup: away reads first (left, or the top line),
/// home second, wherever two teams are shown as a pair.
enum MatchupSide: Hashable, Sendable {
    case away
    case home
}

/// One team's line of a matchup, as an `AgendaRow` or a `ScoreCard` draws
/// it: its name, its score once there is one, and whether it is the side
/// to pick out. Emphasised is the winner or the side ahead, in bold;
/// before a game, the followed team, in semibold. A side that isn't, once
/// there are scores, is drawn in the metadata grey.
struct MatchupLine: Equatable, Sendable {
    var name: String
    var score: String?
    var isEmphasized: Bool

    init(name: String, score: String? = nil, isEmphasized: Bool = false) {
        self.name = name
        self.score = score
        self.isEmphasized = isEmphasized
    }
}

/// A `MatchupLine` drawn: crest, name, score.
private struct MatchupLineView<Crest: View>: View {
    let line: MatchupLine
    let crest: Crest

    @ScaledMetric(relativeTo: .subheadline) private var minHeight: CGFloat = 28

    init(line: MatchupLine, @ViewBuilder crest: () -> Crest) {
        self.line = line
        self.crest = crest()
    }

    /// Primary ink, unless the other side is the one picked out.
    private var ink: Color {
        line.isEmphasized || line.score == nil ? Color.primary : Theme.Palette.metadata
    }

    var body: some View {
        HStack(spacing: Theme.Grid.x1) {
            crest
            Text(line.name)
                .font(line.isEmphasized ? Theme.Typography.rowEmphasized : Theme.Typography.row)
                .foregroundStyle(ink)
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
            if let score = line.score {
                Text(score)
                    .font(line.isEmphasized ? Theme.Typography.rowFigureLeading : Theme.Typography.rowFigureTrailing)
                    .foregroundStyle(ink)
                    .lineLimit(1)
            }
        }
        .frame(minHeight: minHeight)
    }
}

/// One game in a dated list ("This Week", a schedule): the day, the two
/// teams away over home with their scores, and the game's status at the
/// trailing edge ("12:20 AM" over "NBC"; a result's letter and "Final").
/// At least 72 pt tall, with a hairline under it unless it is the last.
/// At accessibility text sizes the three parts stack.
///
/// A plain button when it has an `action`. `crest` is handed the side and
/// the size to draw its crest at.
struct AgendaRow<Crest: View>: View {
    let dayLabel: String
    let dayNumber: String
    let isToday: Bool
    let away: MatchupLine
    let home: MatchupLine
    let status: String
    let statusDetail: String?
    let outcome: Record.Outcome?
    let isLive: Bool
    let showsDivider: Bool
    let spokenLabel: String?
    let identifier: String?
    let action: (@MainActor () -> Void)?
    let crest: @MainActor (MatchupSide, CGFloat) -> Crest

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .subheadline) private var crestSize: CGFloat = Theme.Layout.Crest.s
    @ScaledMetric(relativeTo: .caption) private var dateWidth: CGFloat = 44
    @ScaledMetric(relativeTo: .subheadline) private var statusWidth: CGFloat = 80

    /// - Parameters:
    ///   - dayLabel: the weekday, or "Today" ("Mon"); set as an eyebrow.
    ///   - dayNumber: the day of the month ("26").
    ///   - isToday: draws the day's label in the link colour.
    ///   - status: the start time, "Final", or "Live".
    ///   - statusDetail: the channel, league or clock beneath it.
    ///   - outcome: the followed team's result, lettered before `status`
    ///     in the outcome's colour.
    ///   - isLive: puts the live dot before `status`.
    init(
        dayLabel: String,
        dayNumber: String,
        isToday: Bool = false,
        away: MatchupLine,
        home: MatchupLine,
        status: String,
        statusDetail: String? = nil,
        outcome: Record.Outcome? = nil,
        isLive: Bool = false,
        showsDivider: Bool = true,
        accessibilityLabel: String? = nil,
        identifier: String? = nil,
        action: (@MainActor () -> Void)? = nil,
        @ViewBuilder crest: @escaping @MainActor (MatchupSide, CGFloat) -> Crest
    ) {
        self.dayLabel = dayLabel
        self.dayNumber = dayNumber
        self.isToday = isToday
        self.away = away
        self.home = home
        self.status = status
        self.statusDetail = statusDetail
        self.outcome = outcome
        self.isLive = isLive
        self.showsDivider = showsDivider
        self.spokenLabel = accessibilityLabel
        self.identifier = identifier
        self.action = action
        self.crest = crest
    }

    private var stacks: Bool { dynamicTypeSize.isAccessibilitySize }

    private var date: some View {
        let layout = stacks
            ? AnyLayout(HStackLayout(alignment: .firstTextBaseline, spacing: Theme.Grid.x1))
            : AnyLayout(VStackLayout(alignment: .center, spacing: 0))
        return layout {
            Text(dayLabel)
                .eyebrowStyle()
                .foregroundStyle(isToday ? AnyShapeStyle(Theme.Palette.link) : AnyShapeStyle(Theme.Palette.metadata))
                .lineLimit(1)
                .fixedSize()
            Text(dayNumber)
                .font(Theme.Typography.figure)
                .foregroundStyle(Color.primary)
                .lineLimit(1)
        }
        .frame(minWidth: stacks ? nil : dateWidth)
    }

    private var teams: some View {
        VStack(spacing: Theme.Grid.half) {
            MatchupLineView(line: away) {
                crest(.away, crestSize)
                    .frame(width: crestSize, height: crestSize)
            }
            MatchupLineView(line: home) {
                crest(.home, crestSize)
                    .frame(width: crestSize, height: crestSize)
            }
        }
        .frame(maxWidth: .infinity)
    }

    /// The outcome's colour: the word carries the result, the colour only
    /// echoes it.
    private var outcomeColor: Color {
        switch outcome {
        case .win: Theme.Outcome.win
        case .loss: Theme.Outcome.loss
        default: Theme.Palette.metadata
        }
    }

    private var statusTitle: Text {
        guard let outcome else { return Text(status) }
        let letter: Text = Text(outcome.letter)
            .foregroundStyle(outcomeColor)
        return Text("\(letter) · \(status)")
    }

    private var statusColumn: some View {
        VStack(alignment: stacks ? .leading : .trailing, spacing: 0) {
            HStack(spacing: Theme.Grid.half) {
                if isLive {
                    LiveDot()
                }
                statusTitle
                    .font(Theme.Typography.rowEmphasized)
                    .monospacedDigit()
                    .foregroundStyle(Color.primary)
            }
            if let statusDetail {
                Text(statusDetail)
                    .font(Theme.Typography.metadata)
                    .monospacedDigit()
                    .foregroundStyle(Theme.Palette.metadata)
            }
        }
        .lineLimit(1)
        .frame(minWidth: stacks ? nil : statusWidth, alignment: stacks ? .leading : .trailing)
    }

    private var row: some View {
        let layout = stacks
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Theme.Grid.x1))
            : AnyLayout(HStackLayout(alignment: .center, spacing: Theme.Grid.x2))
        return layout {
            date
            teams
            statusColumn
        }
        .padding(.vertical, stacks ? Theme.Grid.x1 : 0)
        .frame(maxWidth: .infinity, minHeight: Theme.Layout.Row.agenda, alignment: .leading)
        .contentShape(.rect)
        .overlay(alignment: .bottom) {
            if showsDivider {
                Divider()
            }
        }
    }

    var body: some View {
        KitTappable(action: action, label: spokenLabel, identifier: identifier) {
            row
        }
    }
}

/// One game on a rail ("Around Your Leagues"): the two teams away over
/// home with their scores, and one status line beneath ("Final",
/// "Tomorrow 1:00 AM", or the live dot, "Live" and the clock). 168 by 100
/// at the default text size, on the card surface.
///
/// A plain button when it has an `action`. `crest` is handed the side and
/// the size to draw its crest at.
struct ScoreCard<Crest: View>: View {
    let away: MatchupLine
    let home: MatchupLine
    let status: String
    let isLive: Bool
    let surface: Color
    let spokenLabel: String?
    let identifier: String?
    let action: (@MainActor () -> Void)?
    let crest: @MainActor (MatchupSide, CGFloat) -> Crest

    @ScaledMetric(relativeTo: .subheadline) private var width: CGFloat = 168
    @ScaledMetric(relativeTo: .subheadline) private var minHeight: CGFloat = 100
    @ScaledMetric(relativeTo: .subheadline) private var crestSize: CGFloat = Theme.Layout.Crest.s

    /// - Parameters:
    ///   - status: the status line; while `isLive`, where the game is
    ///     ("3rd 7:21"), drawn after the dot and "Live".
    ///   - surface: the card's fill: the content card on the page (the
    ///     default), `Theme.Surface.insetCard` inside another card.
    init(
        away: MatchupLine,
        home: MatchupLine,
        status: String,
        isLive: Bool = false,
        surface: Color = Theme.Surface.contentCard,
        accessibilityLabel: String? = nil,
        identifier: String? = nil,
        action: (@MainActor () -> Void)? = nil,
        @ViewBuilder crest: @escaping @MainActor (MatchupSide, CGFloat) -> Crest
    ) {
        self.away = away
        self.home = home
        self.status = status
        self.isLive = isLive
        self.surface = surface
        self.spokenLabel = accessibilityLabel
        self.identifier = identifier
        self.action = action
        self.crest = crest
    }

    @ViewBuilder
    private var statusLine: some View {
        if isLive {
            LiveBadge(detail: status.isEmpty ? nil : status)
        } else {
            Text(status)
                .font(Theme.Typography.label)
                .monospacedDigit()
                .foregroundStyle(Theme.Palette.metadata)
                .lineLimit(1)
        }
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: Theme.Grid.half) {
            MatchupLineView(line: away) {
                crest(.away, crestSize)
                    .frame(width: crestSize, height: crestSize)
            }
            MatchupLineView(line: home) {
                crest(.home, crestSize)
                    .frame(width: crestSize, height: crestSize)
            }
            statusLine
                .padding(.top, Theme.Grid.half)
        }
        .padding(.horizontal, Theme.Layout.cardPadding)
        .padding(.vertical, Theme.Grid.x1)
        .frame(width: width, alignment: .leading)
        .frame(minHeight: minHeight)
        .background(surface, in: Theme.Radius.innerShape)
        .contentShape(Theme.Radius.innerShape)
    }

    var body: some View {
        KitTappable(action: action, label: spokenLabel, identifier: identifier) {
            card
        }
    }
}

/// A row of cards that scrolls sideways: score cards, performer cards,
/// filter chips. 8 pt between items. Put it in a page column padded by
/// `margin`: it reaches out to the column's edges and keeps the margin as
/// the scroll content's own, so cards line up with the page at rest and
/// run off the screen's edge as they scroll.
struct CardRail<Content: View>: View {
    let spacing: CGFloat
    let margin: CGFloat
    let content: Content

    init(
        spacing: CGFloat = Theme.Layout.groupGap,
        margin: CGFloat = Theme.Layout.compactScreenMargin,
        @ViewBuilder content: () -> Content
    ) {
        self.spacing = spacing
        self.margin = margin
        self.content = content()
    }

    var body: some View {
        ScrollView(.horizontal) {
            HStack(alignment: .top, spacing: spacing) {
                content
            }
        }
        .contentMargins(.horizontal, margin, for: .scrollContent)
        .scrollIndicators(.hidden)
        .padding(.horizontal, -margin)
    }
}

/// `CardRail`, by what it holds.
typealias ScoreCardRail<Content: View> = CardRail<Content>
typealias PerformerRail<Content: View> = CardRail<Content>
typealias FilterChipRow<Content: View> = CardRail<Content>

// MARK: - Team tile

/// A followed team at a glance: its crest and name, one figure (a record,
/// "Preseason"), a line of detail ("1st in AFC") and a foot (a form guide,
/// or a line such as "Season over"). The team's colour deepening to its
/// foot, 148 pt tall, in the ink that reads on it. In dark mode the fill
/// is brought into one lightness band with a faint rim, so a navy stays
/// visible on black beside a red.
///
/// A plain button when it has an `action`. `crest` is handed the size to
/// draw at and the tile's colours (draw a cut-out crest on
/// `colors.fillHex`); `foot` is handed the colours for a `FormDots`.
struct TeamTile<Crest: View, Foot: View>: View {
    let name: String
    let fillHex: String
    let figure: String?
    let detail: String?
    let spokenLabel: String?
    let identifier: String?
    let action: (@MainActor () -> Void)?
    let crest: @MainActor (CGFloat, Theme.TilePalette) -> Crest
    let foot: @MainActor (Theme.TilePalette) -> Foot

    @Environment(\.colorScheme) private var colorScheme
    @ScaledMetric(relativeTo: .headline) private var crestSize: CGFloat = Theme.Layout.Crest.m
    @ScaledMetric(relativeTo: .headline) private var minHeight: CGFloat = 148

    private var settings = AdaptiveSettings()

    init(
        name: String,
        fillHex: String,
        figure: String? = nil,
        detail: String? = nil,
        accessibilityLabel: String? = nil,
        identifier: String? = nil,
        action: (@MainActor () -> Void)? = nil,
        @ViewBuilder crest: @escaping @MainActor (CGFloat, Theme.TilePalette) -> Crest,
        @ViewBuilder foot: @escaping @MainActor (Theme.TilePalette) -> Foot
    ) {
        self.name = name
        self.fillHex = fillHex
        self.figure = figure
        self.detail = detail
        self.spokenLabel = accessibilityLabel
        self.identifier = identifier
        self.action = action
        self.crest = crest
        self.foot = foot
    }

    private func header(_ colors: Theme.TilePalette) -> some View {
        HStack(spacing: Theme.Grid.x1) {
            crest(crestSize, colors)
                .frame(width: crestSize, height: crestSize)
            // Shrinks before it cuts: a name with a code after it
            // ("Jayhawks MBB") must keep the code, which is what tells
            // the tile from the next one.
            Text(name)
                .font(Theme.Typography.headline)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(minHeight: crestSize)
    }

    private func content(_ colors: Theme.TilePalette) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            header(colors)
            if let figure {
                Text(figure)
                    .font(Theme.Typography.figure)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .padding(.top, Theme.Grid.x1)
            }
            if let detail {
                Text(detail)
                    .font(Theme.Typography.metadata)
                    .lineLimit(1)
            }
            Spacer(minLength: Theme.Grid.x1)
            foot(colors)
        }
    }

    private func tile(_ colors: Theme.TilePalette) -> some View {
        let shape = Theme.Radius.innerShape
        return content(colors)
            .foregroundStyle(colors.ink)
            .padding(Theme.Layout.cardPadding)
            .frame(maxWidth: .infinity, minHeight: minHeight, alignment: .topLeading)
            .background(
                LinearGradient(
                    colors: [colors.fill, colors.foot],
                    startPoint: UnitPoint(x: 0.33, y: 0),
                    endPoint: UnitPoint(x: 0.67, y: 1)
                ),
                in: shape
            )
            .overlay {
                if colorScheme == .dark {
                    shape
                        .strokeBorder(colors.ink.opacity(0.2), lineWidth: 1)
                        .allowsHitTesting(false)
                }
            }
            .contentShape(shape)
    }

    var body: some View {
        let colors = Theme.TilePalette(fillHex: fillHex, scheme: colorScheme, intensity: settings.ambientIntensity)
        KitTappable(action: action, label: spokenLabel, identifier: identifier) {
            tile(colors)
        }
    }
}

/// A team tile's foot as one line of text ("Season over"), or nothing.
struct TeamTileFootnote: View {
    let text: String?

    init(text: String?) {
        self.text = text
    }

    var body: some View {
        if let text {
            Text(text)
                .font(Theme.Typography.metadata)
                .lineLimit(1)
        }
    }
}

extension TeamTile where Foot == TeamTileFootnote {
    /// A tile whose foot is a line of text, or empty.
    init(
        name: String,
        fillHex: String,
        figure: String? = nil,
        detail: String? = nil,
        footnote: String?,
        accessibilityLabel: String? = nil,
        identifier: String? = nil,
        action: (@MainActor () -> Void)? = nil,
        @ViewBuilder crest: @escaping @MainActor (CGFloat, Theme.TilePalette) -> Crest
    ) {
        self.init(
            name: name,
            fillHex: fillHex,
            figure: figure,
            detail: detail,
            accessibilityLabel: accessibilityLabel,
            identifier: identifier,
            action: action,
            crest: crest,
            foot: { _ in TeamTileFootnote(text: footnote) }
        )
    }
}

// MARK: - Performer card

/// A statistical leader on a rail ("Top Performers", a team's Leaders):
/// the player's headshot on a faint field of their team's colour with the
/// team's crest in its corner, then the figure beside a bar of the team's
/// accent, the stat's label and the player's name. 128 pt wide on the card
/// surface, or the row's full width when `fillsWidth`.
///
/// A plain button when it has an `action`. `headshot` and `crest` are each
/// handed the size to draw at; the headshot is clipped to a circle here.
struct PerformerCard<Headshot: View, Crest: View>: View {
    let figure: String
    let label: String
    let name: String
    let fillHex: String
    let alternateHex: String?
    let fillsWidth: Bool
    let surface: Color
    let spokenLabel: String?
    let identifier: String?
    let action: (@MainActor () -> Void)?
    let headshot: @MainActor (CGFloat) -> Headshot
    let crest: @MainActor (CGFloat) -> Crest

    @Environment(\.colorScheme) private var colorScheme
    @ScaledMetric(relativeTo: .footnote) private var width: CGFloat = 128
    @ScaledMetric(relativeTo: .footnote) private var fieldHeight: CGFloat = 88
    @ScaledMetric(relativeTo: .footnote) private var headshotSize: CGFloat = 72
    @ScaledMetric(relativeTo: .footnote) private var crestSize: CGFloat = 20
    @ScaledMetric(relativeTo: .title2) private var barHeight: CGFloat = 20

    private var settings = AdaptiveSettings()

    /// - Parameters:
    ///   - fillHex: the player's team's colour (`TeamColors.fillHex(for:)`).
    ///   - alternateHex: the team's alternate colour, which the accent bar
    ///     may take where the team colour would vanish on the card.
    ///   - surface: the card's fill: the content card on the page (the
    ///     default), `Theme.Surface.insetCard` inside another card.
    init(
        figure: String,
        label: String,
        name: String,
        fillHex: String,
        alternateHex: String? = nil,
        fillsWidth: Bool = false,
        surface: Color = Theme.Surface.contentCard,
        accessibilityLabel: String? = nil,
        identifier: String? = nil,
        action: (@MainActor () -> Void)? = nil,
        @ViewBuilder headshot: @escaping @MainActor (CGFloat) -> Headshot,
        @ViewBuilder crest: @escaping @MainActor (CGFloat) -> Crest
    ) {
        self.figure = figure
        self.label = label
        self.name = name
        self.fillHex = fillHex
        self.alternateHex = alternateHex
        self.fillsWidth = fillsWidth
        self.surface = surface
        self.spokenLabel = accessibilityLabel
        self.identifier = identifier
        self.action = action
        self.headshot = headshot
        self.crest = crest
    }

    /// The field behind the headshot: the team's page tint, or the inset
    /// surface where the ambient light is off or lowered.
    private var field: Color {
        let intensity = settings.ambientIntensity
        guard intensity >= 1 else { return Theme.Surface.insetCard }
        let hex = colorScheme == .dark
            ? Theme.Ambient.topGlow(fill: fillHex, scheme: .dark)
            : Theme.Ambient.pageField(fill: fillHex, scheme: .light)
        return Color(hexString: hex)
    }

    /// The team's accent, kept visible on the card in either appearance.
    private var accent: Color {
        let surfaceHex = colorScheme == .dark ? TeamColors.darkAccentSurfaceHex : TeamColors.lightAccentSurfaceHex
        return Color(hexString: TeamColors.accentHex(fillHex, alternate: alternateHex, on: surfaceHex))
    }

    private var portrait: some View {
        ZStack(alignment: .topLeading) {
            field
            headshot(headshotSize)
                .frame(width: headshotSize, height: headshotSize)
                .clipShape(Circle())
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            crest(crestSize)
                .frame(width: crestSize, height: crestSize)
                .padding(Theme.Grid.x1)
        }
        .frame(height: fieldHeight)
    }

    private var caption: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: Theme.Grid.x1) {
                Capsule()
                    .fill(accent)
                    .frame(width: Theme.Grid.half, height: barHeight)
                    .accessibilityHidden(true)
                Text(figure)
                    .font(Theme.Typography.figure)
                    .foregroundStyle(Color.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            Text(label)
                .font(Theme.Typography.label)
                .foregroundStyle(Theme.Palette.metadata)
                .lineLimit(1)
            Text(name)
                .font(Theme.Typography.metadata)
                .foregroundStyle(Color.primary)
                .lineLimit(1)
        }
        .padding(.horizontal, Theme.Layout.cardPadding)
        .padding(.top, Theme.Grid.x1)
        .padding(.bottom, Theme.Layout.cardPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var card: some View {
        VStack(spacing: 0) {
            portrait
            caption
        }
        .frame(width: fillsWidth ? nil : width)
        .frame(maxWidth: fillsWidth ? CGFloat.infinity : nil)
        .background(surface, in: Theme.Radius.innerShape)
        .clipShape(Theme.Radius.innerShape)
        .contentShape(Theme.Radius.innerShape)
    }

    var body: some View {
        KitTappable(action: action, label: spokenLabel, identifier: identifier) {
            card
        }
    }
}

// MARK: - News

/// A story's source line: the team's crest and name it is tagged with,
/// then the outlet and when ("Chiefs · ESPN · 3 hours ago"). 13 pt, in the
/// metadata grey unless given a colour (white, on a photo). One line.
///
/// `crest` is handed the size to draw at.
struct CrestByline<Crest: View>: View {
    let team: String?
    let detail: String
    let color: Color?
    let crest: @MainActor (CGFloat) -> Crest

    @ScaledMetric(relativeTo: .footnote) private var crestSize: CGFloat = Theme.Layout.Crest.xs

    init(
        team: String?,
        detail: String,
        color: Color? = nil,
        @ViewBuilder crest: @escaping @MainActor (CGFloat) -> Crest
    ) {
        self.team = team
        self.detail = detail
        self.color = color
        self.crest = crest
    }

    private var line: Text {
        guard let team, !team.isEmpty else { return Text(detail) }
        let name: Text = Text(team)
            .fontWeight(.semibold)
        return Text("\(name) · \(detail)")
    }

    var body: some View {
        HStack(spacing: Theme.Grid.half) {
            crest(crestSize)
                .frame(width: crestSize, height: crestSize)
            line
                .lineLimit(1)
        }
        .font(Theme.Typography.metadata)
        .foregroundStyle(color ?? Theme.Palette.metadata)
        .accessibilityElement(children: .combine)
    }
}

/// A story's source line with no crest: the outlet and when.
struct PlainByline: View {
    let detail: String
    let color: Color?

    init(_ detail: String, color: Color? = nil) {
        self.detail = detail
        self.color = color
    }

    var body: some View {
        Text(detail)
            .font(Theme.Typography.metadata)
            .foregroundStyle(color ?? Theme.Palette.metadata)
            .lineLimit(1)
    }
}

/// The story a news section leads with: its photo, 264 pt tall, with the
/// headline and byline in white over a scrim at its foot. No card behind
/// it: the photo is the card. Give the byline white
/// (`CrestByline(…, color: .white)`).
///
/// A plain button when it has an `action`.
struct NewsLeadCard<Byline: View>: View {
    let headline: String
    let imageURL: URL?
    let spokenLabel: String?
    let identifier: String?
    let action: (@MainActor () -> Void)?
    let byline: Byline

    @ScaledMetric(relativeTo: .title2) private var minHeight: CGFloat = 264
    @ScaledMetric(relativeTo: .title2) private var scrimHeight: CGFloat = 176

    init(
        headline: String,
        imageURL: URL?,
        accessibilityLabel: String? = nil,
        identifier: String? = nil,
        action: (@MainActor () -> Void)? = nil,
        @ViewBuilder byline: () -> Byline
    ) {
        self.headline = headline
        self.imageURL = imageURL
        self.spokenLabel = accessibilityLabel
        self.identifier = identifier
        self.action = action
        self.byline = byline()
    }

    /// Deepens down the photo's foot, where the text sits.
    private static var scrimStops: [Theme.ScrimStop] {
        [
            Theme.ScrimStop(opacity: 0, location: 0),
            Theme.ScrimStop(opacity: 0.72, location: 0.52),
            Theme.ScrimStop(opacity: 0.86, location: 1),
        ]
    }

    private var photo: some View {
        RemoteImage(url: imageURL) {
            RemoteImagePlaceholder()
        }
        .scaledToFill()
        .accessibilityHidden(true)
    }

    private var card: some View {
        VStack(alignment: .leading, spacing: Theme.Grid.x1) {
            Text(headline)
                .font(Theme.Typography.sectionTitle.leading(.tight))
                .foregroundStyle(Color.white)
                .multilineTextAlignment(.leading)
                .lineLimit(4)
            byline
        }
        .padding(Theme.Layout.cardPadding)
        .frame(maxWidth: .infinity, minHeight: minHeight, alignment: .bottomLeading)
        .background(alignment: .bottom) {
            Color.black
                .adaptiveGradientScrim(Self.scrimStops)
                .frame(height: scrimHeight)
        }
        .background {
            photo
        }
        .clipShape(Theme.Radius.cardShape)
        .contentShape(Theme.Radius.cardShape)
    }

    var body: some View {
        KitTappable(action: action, label: spokenLabel, identifier: identifier) {
            card
        }
    }
}

/// A story in a list: its thumbnail, the headline, an optional summary and
/// its byline, with a hairline under it unless it is the last. No card
/// behind it: the rows sit on the page. At accessibility text sizes the
/// thumbnail moves above the text.
///
/// A plain button when it has an `action`.
struct NewsStoryRow<Byline: View>: View {
    let headline: String
    let summary: String?
    let imageURL: URL?
    let thumbnailSize: CGFloat
    let showsDivider: Bool
    let spokenLabel: String?
    let identifier: String?
    let action: (@MainActor () -> Void)?
    let byline: Byline

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @ScaledMetric(relativeTo: .headline) private var thumbnailScale: CGFloat = 1

    /// - Parameters:
    ///   - summary: the story's summary, up to three lines; `nil` in a
    ///     compact row.
    ///   - thumbnailSize: `Theme.Layout.thumbnail` in a compact row,
    ///     `Theme.Layout.largeThumbnail` beside a summary.
    init(
        headline: String,
        summary: String? = nil,
        imageURL: URL?,
        thumbnailSize: CGFloat = Theme.Layout.thumbnail,
        showsDivider: Bool = true,
        accessibilityLabel: String? = nil,
        identifier: String? = nil,
        action: (@MainActor () -> Void)? = nil,
        @ViewBuilder byline: () -> Byline
    ) {
        self.headline = headline
        self.summary = summary
        self.imageURL = imageURL
        self.thumbnailSize = thumbnailSize
        self.showsDivider = showsDivider
        self.spokenLabel = accessibilityLabel
        self.identifier = identifier
        self.action = action
        self.byline = byline()
    }

    private var stacks: Bool { dynamicTypeSize.isAccessibilitySize }

    private var thumbnail: some View {
        let side = thumbnailSize * thumbnailScale
        // A clear frame carries the size, so a filled image can't widen
        // the row; the image is drawn over it.
        return Color.clear
            .frame(width: stacks ? nil : side, height: side)
            .frame(maxWidth: stacks ? CGFloat.infinity : nil)
            .overlay {
                RemoteImage(url: imageURL) {
                    RemoteImagePlaceholder()
                }
                .scaledToFill()
            }
            .clipShape(Theme.Radius.smallShape)
            .accessibilityHidden(true)
    }

    private var text: some View {
        VStack(alignment: .leading, spacing: Theme.Grid.half) {
            Text(headline)
                .font(Theme.Typography.headline.leading(.tight))
                .foregroundStyle(Color.primary)
                .multilineTextAlignment(.leading)
                .lineLimit(stacks ? nil : 3)
            if let summary, !summary.isEmpty {
                Text(summary)
                    .font(Theme.Typography.summary)
                    .foregroundStyle(Theme.Palette.metadata)
                    .multilineTextAlignment(.leading)
                    .lineLimit(3)
            }
            byline
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var row: some View {
        let layout = stacks
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: Theme.Grid.x1))
            : AnyLayout(HStackLayout(alignment: .top, spacing: Theme.Grid.x2))
        return layout {
            thumbnail
            text
        }
        .padding(.vertical, Theme.Grid.x2)
        .contentShape(.rect)
        .overlay(alignment: .bottom) {
            if showsDivider {
                Divider()
            }
        }
    }

    var body: some View {
        KitTappable(action: action, label: spokenLabel, identifier: identifier) {
            row
        }
    }
}

/// One choice in a row of filters ("All", a team): a capsule 32 pt tall in
/// a 44 pt touch target, opaque on the page, the selected one inverted
/// (black on a light page, white on a dark one). Carries the selected
/// trait. Never glass: it is a control in the page, not chrome. Put a row
/// of them in a `FilterChipRow`.
struct FilterChip: View {
    let title: String
    let isSelected: Bool
    let identifier: String?
    let action: @MainActor () -> Void

    init(
        _ title: String,
        isSelected: Bool,
        identifier: String? = nil,
        action: @escaping @MainActor () -> Void
    ) {
        self.title = title
        self.isSelected = isSelected
        self.identifier = identifier
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(Theme.Typography.groupLabel)
                .lineLimit(1)
                .foregroundStyle(isSelected ? Theme.Surface.inverseInk : Color.primary)
                .padding(.horizontal, Theme.Grid.x2)
                .frame(minHeight: Theme.Layout.Control.pill)
                .background(isSelected ? Color.primary : Theme.Surface.control, in: Capsule())
                .frame(minHeight: Theme.Layout.minimumHitTarget)
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .optionalAccessibilityIdentifier(identifier)
    }
}
