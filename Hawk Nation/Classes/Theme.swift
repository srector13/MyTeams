//
//  Theme.swift
//  myTeams
//
//  Created by Stephen Rector on 10/3/26.
//  Copyright © 2026 Stephen Rector. All rights reserved.
//

import SwiftUI
import UIKit

// MARK: - Tokens

/// The app's design tokens: one type ramp, one spacing scale, one radius set
/// and the rule for which surfaces are glass (docs/UI_AUDIT_IOS27_GLASSUI.md
/// §4 Phase 0).
///
/// Platform policy (§6): the deployment target stays iOS 26.0 and the app
/// builds with the iOS 27 SDK. Any iOS 27-only API goes behind
/// `if #available(iOS 27, *)` inside the primitives in this file and nowhere
/// else, so call sites never branch.
enum Theme {

    /// The type ramp, as roles. Every role is a Dynamic Type text style
    /// with its weight and digits baked in, so call sites name a role and
    /// never add `.weight()`; all follow Dynamic Type up to AX5 and get SF
    /// Pro's optical sizes for free (X-1). Four weights only: regular,
    /// semibold, bold and heavy. Text is `Color.primary` or
    /// `Palette.metadata`, and links `Palette.link`.
    ///
    /// Sizes below are at the default text size. Pair any adoption with
    /// the fixed-frame fixes so nothing clips (§5.3).
    enum Typography {
        // MARK: Roles

        /// A hero's figure (a countdown, a score, a record) at the default
        /// text size, in points. Not a text style: `display(size:)` builds
        /// the font and `View.displayFont(_:)` scales it with Dynamic Type.
        static let displaySize: CGFloat = 56
        /// The regular-width (iPad) steps of the hero's figure and titles.
        static let regularDisplaySize: CGFloat = 56
        static let regularScreenTitleSize: CGFloat = 40
        static let regularTitleSize: CGFloat = 28

        /// The hero's figure at `size` points: heavy, with fixed-width
        /// digits so a ticking countdown or a live score doesn't jiggle.
        /// Pass a `@ScaledMetric(relativeTo: .largeTitle)` size, or use
        /// `View.displayFont(_:)`, which does.
        static func display(size: CGFloat = displaySize) -> Font {
            Font.system(size: size, weight: .heavy).monospacedDigit()
        }

        /// A bold title at a fixed `size`, for the regular-width steps
        /// (`regularScreenTitleSize`, `regularTitleSize`); scale the size
        /// with `@ScaledMetric(relativeTo: .largeTitle)`.
        static func title(size: CGFloat) -> Font {
            Font.system(size: size, weight: .bold).leading(.tight)
        }

        /// The one name a screen opens on: a team in its hero, a player in
        /// their sheet, an onboarding headline. 34 bold.
        static let screenTitle = Font.largeTitle.bold().leading(.tight)
        /// A page section's heading ("Schedule", "Roster", "News"), on the
        /// page above its card. 22 bold.
        static let sectionTitle = Font.title2.bold()
        /// A big number over a label: a leader's figure, a record on a
        /// team tile, a key stat. 22 bold, fixed-width digits.
        static let figure = Font.title2.bold().monospacedDigit()
        /// The title on a card or a row, a news headline. 17 semibold.
        static let headline = Font.headline
        /// A score in a row. 17 semibold, fixed-width digits; the leader's
        /// or winner's in `rowFigureLeading`, a beaten side's in
        /// `rowFigureTrailing` and the metadata colour.
        static let rowFigure = Font.headline.monospacedDigit()
        /// `rowFigure` for the side ahead: bold.
        static let rowFigureLeading = Font.headline.bold().monospacedDigit()
        /// `rowFigure` for the side behind once a game is over: regular.
        static let rowFigureTrailing = Font.body.monospacedDigit()
        /// Running text, list rows. 17.
        static let body = Font.body
        /// A button's label. 17 semibold.
        static let action = Font.body.weight(.semibold)
        /// A team's name in a row, a table's cells. 15.
        static let row = Font.subheadline
        /// `row` for the side that leads, won, or is followed: semibold.
        static let rowEmphasized = Font.subheadline.weight(.semibold)
        /// A sub-group's label inside a section, in sentence case
        /// ("NFL", "Attacking"). 15 semibold.
        static let groupLabel = Font.subheadline.weight(.semibold)
        /// The link a section header offers ("See All", "Edit"). 15
        /// semibold, in `Palette.link`.
        static let headerLink = Font.subheadline.weight(.semibold)
        /// A story's summary, in the metadata colour. 15.
        static let summary = Font.subheadline
        /// Secondary lines: dates, venues, bylines, a status's detail. 13,
        /// in `Palette.metadata`.
        static let metadata = Font.footnote
        /// The label under or beside a figure, a table's column headings.
        /// 12 semibold.
        static let label = Font.caption.weight(.semibold)
        /// A kicker over a hero or a date ("NEXT UP", "MON"): 12 heavy.
        /// Set with `View.eyebrowStyle()`, which adds the uppercase and
        /// the tracking.
        static let eyebrow = Font.caption.weight(.heavy)
        /// The tracking `View.eyebrowStyle()` sets an eyebrow with.
        static let eyebrowTracking: CGFloat = 0.6
        /// A pill's or badge's text, a form guide's letter. 11 bold.
        static let pill = Font.caption2.weight(.bold).monospacedDigit()

        // MARK: Earlier names

        /// `headline`, by its earlier name.
        static let cardTitle = headline
        /// `figure`, by its earlier name.
        static let statFigure = figure
        /// `label`, by its earlier name.
        static let statLabel = label
        /// `metadata`, by its earlier name.
        static let footnote = metadata
        /// 12 regular, the smallest text the widget sets. No role is this
        /// size and weight: new text takes `metadata` or `label`.
        static let caption = Font.caption
    }

    /// The earlier spacing scale, in points. Kept for the code that still
    /// names it; new layout takes `Grid` and `Layout`, where 12 and 20 are
    /// retired.
    enum Spacing {
        static let xs: CGFloat = 4
        static let s: CGFloat = 8
        static let m: CGFloat = 12
        static let l: CGFloat = 16
        static let xl: CGFloat = 20
    }

    /// The 8 pt grid every margin, gap, padding and size sits on.
    enum Grid {
        /// Between two stacked lines of text that read as one unit, only.
        static let textPair: CGFloat = 2
        /// Inside a row only: an icon to its label, a badge's padding.
        static let half: CGFloat = 4
        /// Inside a group: between its rows, a header and its content.
        static let x1: CGFloat = 8
        /// A container's margin, padding and the gap between containers.
        static let x2: CGFloat = 16
        /// Between sections; the screen margin at regular width.
        static let x3: CGFloat = 24
        static let x4: CGFloat = 32
        static let x5: CGFloat = 40
        static let x6: CGFloat = 48
        static let x8: CGFloat = 64
    }

    /// What the grid's steps are for: a page's margins and gaps, a row's
    /// minimum height, and the sizes crests, headshots and controls come
    /// in. Sizes are at the default text size; scale them with
    /// `@ScaledMetric` where they sit beside text.
    enum Layout {
        /// The page's side margin at compact width, which a card's edge
        /// and a section header's leading edge share.
        static let compactScreenMargin: CGFloat = 16
        /// The page's side margin at regular width (an iPad).
        static let regularScreenMargin: CGFloat = 24

        /// The page's side margin for `sizeClass`
        /// (`@Environment(\.horizontalSizeClass)`).
        static func screenMargin(_ sizeClass: UserInterfaceSizeClass?) -> CGFloat {
            sizeClass == .regular ? regularScreenMargin : compactScreenMargin
        }

        /// Between two cards or tiles.
        static let cardGap: CGFloat = 16
        /// Between two sections of a page.
        static let sectionGap: CGFloat = 24
        /// From a section's header to its content.
        static let headerToContent: CGFloat = 8
        /// Inside a card, and a carousel's content margin.
        static let cardPadding: CGFloat = 16
        /// Between the items of one group: rows, a rail's cards, chips.
        static let groupGap: CGFloat = 8
        /// Extra room under a page's last section, above the tab bar.
        static let tabBarClearance: CGFloat = 24
        /// A section header's row, and the least any control is to touch.
        static let headerHeight: CGFloat = 44
        static let minimumHitTarget: CGFloat = 44

        /// A row's minimum height.
        enum Row {
            /// A table's row: standings, a line score, a box score.
            static let dense: CGFloat = 32
            /// One line of text.
            static let single: CGFloat = 44
            /// Two lines: a timeline entry, a leaderboard row.
            static let double: CGFloat = 56
            /// Two teams, one over the other.
            static let matchup: CGFloat = 64
            /// A dated game: a date, two teams and a status.
            static let agenda: CGFloat = 72
        }

        /// A control's height.
        enum Control {
            /// A full-width button or a segmented picker.
            static let full: CGFloat = 48
            /// A hero's capsule button, a bar's round button.
            static let prominent: CGFloat = 44
            /// A filter chip or a small menu, as drawn; its touch target
            /// is still `minimumHitTarget`.
            static let pill: CGFloat = 32
        }

        /// A crest's side.
        enum Crest {
            /// Inline with text: a byline.
            static let xs: CGFloat = 16
            /// A list or table row, a score card.
            static let s: CGFloat = 24
            /// A card's or tile's header.
            static let m: CGFloat = 32
            /// A sheet's scoreboard, a game card.
            static let l: CGFloat = 48
            /// A hero.
            static let xl: CGFloat = 64
            /// A hero at regular width.
            static let xxl: CGFloat = 96
        }

        /// A headshot's side.
        enum Headshot {
            /// A leaderboard row.
            static let row: CGFloat = 40
            /// A roster or leader card.
            static let card: CGFloat = 64
            /// A player's hero.
            static let hero: CGFloat = 128
        }

        /// A story's thumbnail in a compact row.
        static let thumbnail: CGFloat = 80
        /// A story's thumbnail in a full row, with its summary.
        static let largeThumbnail: CGFloat = 128
    }

    /// Corner radii (X-4), which nest: a shape inset `Layout.cardPadding`
    /// inside a card takes `inner`, and the page a card sits
    /// `Layout.compactScreenMargin` inside takes `page`, so the corners
    /// stay concentric. Buttons, pills and filter chips are capsules.
    enum Radius {
        /// Full-width section cards and sheet hero panels.
        static let card: CGFloat = 32
        /// Tiles, score cards, hero chips and shapes nested inside a card.
        static let inner: CGFloat = 16
        /// The top corners of a page of cards that rises over a hero.
        static let page: CGFloat = 48
        /// Thumbnails.
        static let small: CGFloat = 8
        /// Badges.
        static let badge: CGFloat = 4

        static var cardShape: RoundedRectangle { RoundedRectangle(cornerRadius: card, style: .continuous) }
        static var innerShape: RoundedRectangle { RoundedRectangle(cornerRadius: inner, style: .continuous) }
        static var smallShape: RoundedRectangle { RoundedRectangle(cornerRadius: small, style: .continuous) }
        static var badgeShape: RoundedRectangle { RoundedRectangle(cornerRadius: badge, style: .continuous) }
        /// `page` on top, square at the foot, which runs off the screen.
        static var pageShape: UnevenRoundedRectangle {
            UnevenRoundedRectangle(topLeadingRadius: page, topTrailingRadius: page, style: .continuous)
        }
        /// The page's shape under a hero: `pageShape` in light mode, where
        /// the page rises over the hero; square in dark, where the hero
        /// fades into the page and there is no seam to round.
        static func risingPageShape(scheme: ColorScheme) -> UnevenRoundedRectangle {
            let radius: CGFloat = scheme == .dark ? 0 : page
            return UnevenRoundedRectangle(topLeadingRadius: radius, topTrailingRadius: radius, style: .continuous)
        }
        /// League chips, pills and the crest picker: concentric with the
        /// container they sit in, and never squarer than `inner`.
        static var chip: ConcentricRectangle {
            ConcentricRectangle(corners: .concentric(minimum: .fixed(inner)), isUniform: true)
        }
    }

    /// Which layer is glass (principle B1): content sits on grouped
    /// backgrounds, chrome (bars, floating buttons, the crest picker) is
    /// glass. Never put glass on scrolling content cards, and never stack
    /// glass on glass.
    enum Surface {
        /// The page behind content cards.
        static let content = Color(uiColor: .systemGroupedBackground)
        /// A content card on `content`.
        static let contentCard = Color(uiColor: .secondarySystemGroupedBackground)
        /// A card nested in a `contentCard`: a leader card, a game card's
        /// foot, a skeleton.
        static let insetCard = Color(uiColor: .tertiarySystemGroupedBackground)
        /// A small opaque control on the page or in a section's header (a
        /// filter chip, a scope menu): white in light mode, the raised
        /// grey in dark.
        static let control = Color(uiColor: .tertiarySystemBackground)
        /// Text on a surface filled with `Color.primary`, as a selected
        /// filter chip is: white in light mode, black in dark.
        static let inverseInk = Color(uiColor: .systemBackground)
        /// Floating controls: see `View.glassChrome(in:tint:interactive:)`.
        static var chrome: Glass { .regular }
    }

    /// Text colours beyond the system's label hierarchy.
    enum Palette {
        /// Small grey text: dates, venues, bylines, captions and figure
        /// labels at footnote size and below. The system's secondary label
        /// (#8A8A8E, 3.4:1 on white and 3.3:1 on a grouped card) is below
        /// WCAG AA at those sizes; this reaches 5.2:1 on white and 4.7:1 on
        /// a grouped card in light mode, and 6.0:1 on the dark inset card.
        /// Increase Contrast darkens it further, as it does the system's.
        /// Keep `.secondary` for large titles, where 3:1 is enough.
        static let metadataLightHex = "6C6C70"
        static let metadataDarkHex = "AEAEB2"
        static let metadataLightHighContrastHex = "48484A"
        static let metadataDarkHighContrastHex = "D1D1D6"

        static let metadata: Color = {
            let light = hexColor(metadataLightHex)
            let dark = hexColor(metadataDarkHex)
            let lightHigh = hexColor(metadataLightHighContrastHex)
            let darkHigh = hexColor(metadataDarkHighContrastHex)
            return Color(uiColor: UIColor { traits in
                let high = traits.accessibilityContrast == .high
                if traits.userInterfaceStyle == .dark { return high ? darkHigh : dark }
                return high ? lightHigh : light
            })
        }()

        private static func hexColor(_ hex: String) -> UIColor {
            let value = UInt32(hex, radix: 16) ?? 0
            return UIColor(
                red: CGFloat((value >> 16) & 0xFF) / 255,
                green: CGFloat((value >> 8) & 0xFF) / 255,
                blue: CGFloat(value & 0xFF) / 255,
                alpha: 1
            )
        }
    }

    /// The widest a page's column of content runs (B-14): about a
    /// readable line's width. An iPhone's screen is narrower, so it only
    /// caps an iPad's, where rows and cards ran the width of the screen.
    /// See `View.readableContentWidth(_:)`.
    static let readableWidth: CGFloat = 720

    /// A result's word ("Win", "Loss") in the outcome's colour on a
    /// result row: a deeper green and red in light mode and a paler pair
    /// in dark, so the word reads at 4.5:1 or better on a content card
    /// under the outcome's own wash at either strength
    /// (`selectionWashOpacity`), where the system green and red did not
    /// (about 2.2:1 and 3.5:1). The word carries the outcome; the colour
    /// only echoes it (G-4).
    enum Outcome {
        static let winLightHex = "116329"
        static let winDarkHex = "6EE7A0"
        static let lossLightHex = "9F1A12"
        static let lossDarkHex = "FF9E96"

        static let win = adaptive(light: winLightHex, dark: winDarkHex)
        static let loss = adaptive(light: lossLightHex, dark: lossDarkHex)

        /// `light` in light mode, `dark` in dark mode.
        private static func adaptive(light: String, dark: String) -> Color {
            let lightColor = uiColor(light)
            let darkColor = uiColor(dark)
            return Color(uiColor: UIColor { traits in
                traits.userInterfaceStyle == .dark ? darkColor : lightColor
            })
        }

        /// A six-digit hex colour; the constants above all are.
        private static func uiColor(_ hex: String) -> UIColor {
            let value = UInt32(hex, radix: 16) ?? 0
            return UIColor(
                red: CGFloat((value >> 16) & 0xFF) / 255,
                green: CGFloat((value >> 8) & 0xFF) / 255,
                blue: CGFloat(value & 0xFF) / 255,
                alpha: 1
            )
        }
    }

    /// The opacity of the team-colour wash behind a followed row (a
    /// standings row, a leaderboard row): faint by default, twice as strong
    /// under Increase Contrast. The wash only backs up the row's star and
    /// `isSelected` trait, which carry the meaning without colour (T-7,
    /// LL-2); text sits on it, so it stays well short of a scrim.
    static func selectionWashOpacity(contrast: ColorSchemeContrast) -> Double {
        contrast == .increased ? 0.3 : 0.15
    }

    /// The opacity to draw a scrim at, given the accessibility settings: a
    /// third of the way to opaque under Increase Contrast, and opaque under
    /// Reduce Transparency. Pure so it can be unit-tested.
    static func scrimOpacity(_ base: Double, contrast: ColorSchemeContrast, reduceTransparency: Bool) -> Double {
        if reduceTransparency { return 1 }
        let clamped = min(max(base, 0), 1)
        return contrast == .increased ? clamped + (1 - clamped) / 3 : clamped
    }

    /// One stop of a gradient scrim: its opacity at `location`, from 0 at
    /// the gradient's start to 1 at its end.
    struct ScrimStop: Equatable, Sendable {
        var opacity: Double
        var location: CGFloat
    }

    /// `scrimOpacity(_:contrast:reduceTransparency:)` at every stop of a
    /// gradient scrim: each stop raised a third of the way to opaque under
    /// Increase Contrast, and all of them opaque, one flat scrim, under
    /// Reduce Transparency. Pure so it can be unit-tested.
    static func scrimStops(_ stops: [ScrimStop], contrast: ColorSchemeContrast, reduceTransparency: Bool) -> [ScrimStop] {
        stops.map { stop in
            ScrimStop(
                opacity: scrimOpacity(stop.opacity, contrast: contrast, reduceTransparency: reduceTransparency),
                location: stop.location
            )
        }
    }

    /// Loading placeholders: the skeleton blocks and the redacted layouts
    /// that stand in for content until it loads (X-6, D-7).
    enum Placeholder {
        /// The pulse's floor. Placeholders draw in the system fill, which
        /// is already translucent, so they pulse between half and full
        /// strength.
        static let minOpacity: Double = 0.5
        /// The pulse's peak.
        static let maxOpacity: Double = 1
        /// Under Reduce Motion the placeholder holds still midway through
        /// the pulse, in the same tone.
        static let restingOpacity: Double = 0.75

        /// The pulse: two seconds up, two seconds down, for as long as the
        /// placeholder shows.
        static var pulse: Animation {
            .easeInOut(duration: 2).repeatForever(autoreverses: true)
        }

        /// The placeholder's opacity at either end of the pulse (`raised`),
        /// or at rest under Reduce Motion. Pure so it can be unit-tested.
        static func opacity(raised: Bool, reduceMotion: Bool) -> Double {
            if reduceMotion { return restingOpacity }
            return raised ? maxOpacity : minOpacity
        }
    }

    /// The app's few animations and transitions (Phase 3), each with its
    /// Reduce Motion fallback, so call sites name a role and never read the
    /// setting themselves. Applied through `View.motionAnimation(_:value:)`,
    /// `scoreTransition(value:)` and `zoomTransition(sourceID:in:)`.
    enum Motion {
        /// A selection moving between items: the crest picker's pill, a
        /// league chip (H-7, B-4).
        static let selection: Animation = .bouncy
        /// A control changing state in place: a follow toggle, a player
        /// sheet's tab (B-2, P-7).
        static let stateChange: Animation = .snappy
        /// A score's digits rolling to the new figure (G-5, X-12, LA-3).
        static let score: Animation = .snappy
        /// How long a Reduce Motion cross-fade takes, in seconds.
        static let reducedFadeDuration: Double = 0.2
        /// The cross-fade a score, a morphing control or a collapsing
        /// hero's title takes under Reduce Motion: no movement, only the
        /// old fading into the new.
        static let reducedFade: Animation = .easeInOut(duration: reducedFadeDuration)

        /// `animation`, or none under Reduce Motion, so the change lands at
        /// once rather than moving. Pure so it can be unit-tested.
        static func animation(_ animation: Animation, reduceMotion: Bool) -> Animation? {
            reduceMotion ? nil : animation
        }

        /// How a score changes: its digits roll towards `value`, or, under
        /// Reduce Motion, the old figure cross-fades into the new. `value`
        /// should only rise as the game goes on (both sides' scores
        /// summed), so the digits roll one way. Pure so it can be
        /// unit-tested.
        static func scoreTransition(value: Double, reduceMotion: Bool) -> ContentTransition {
            reduceMotion ? .opacity : .numericText(value: value)
        }

        /// The animation a score's transition plays in.
        static func scoreAnimation(reduceMotion: Bool) -> Animation {
            reduceMotion ? reducedFade : score
        }
    }

    /// Accessibility settings asked for in the launch environment by the
    /// GlassUI screenshot pass (`GlassUIScreenshotTests`). XCUITest can't
    /// switch Increase Contrast, Reduce Transparency or Reduce Motion on
    /// in-process, so the app stands them in: Increase Contrast for every
    /// view below the root (`View.launchAccessibilityOverrides()`), Reduce
    /// Transparency and Reduce Motion for the primitives in this file, the
    /// only app code that adapts to them. Low Power Mode, which holds the
    /// ambient light still, is stood in the same way. All off unless a key
    /// is "1".
    struct LaunchAccessibility: Equatable, Sendable {
        static let increaseContrastKey = "GLASSUI_INCREASE_CONTRAST"
        static let reduceTransparencyKey = "GLASSUI_REDUCE_TRANSPARENCY"
        static let reduceMotionKey = "GLASSUI_REDUCE_MOTION"
        static let lowPowerKey = "GLASSUI_LOW_POWER"

        let increaseContrast: Bool
        let reduceTransparency: Bool
        let reduceMotion: Bool
        let lowPower: Bool

        init(environment: [String: String]) {
            increaseContrast = environment[Self.increaseContrastKey] == "1"
            reduceTransparency = environment[Self.reduceTransparencyKey] == "1"
            reduceMotion = environment[Self.reduceMotionKey] == "1"
            lowPower = environment[Self.lowPowerKey] == "1"
        }

        /// This launch's settings.
        static let current = LaunchAccessibility(environment: ProcessInfo.processInfo.environment)
    }
}

// MARK: - Glass primitives

extension View {
    /// Glass for a custom floating control (B3), in `shape`. `tint` carries
    /// meaning (the selected team, a primary action), not decoration;
    /// `interactive` makes it react to touch.
    ///
    /// Only for chrome. Content cards stay on `Theme.Surface`.
    func glassChrome(in shape: some Shape, tint: Color? = nil, interactive: Bool = false) -> some View {
        // The one place an iOS 27 refinement of `Glass` may branch:
        // `if #available(iOS 27, *) { … } else { … }`.
        var glass = Theme.Surface.chrome
        if let tint {
            glass = glass.tint(tint)
        }
        if interactive {
            glass = glass.interactive()
        }
        return glassEffect(glass, in: shape)
    }

    /// `glassChrome(in:tint:interactive:)` in a `Radius.chip`.
    func glassChrome(tint: Color? = nil, interactive: Bool = false) -> some View {
        glassChrome(in: Theme.Radius.chip, tint: tint, interactive: interactive)
    }

    /// A section's inset rounded card on the grouped page (T-4). Not glass:
    /// content cards scroll, and glass is for the chrome above them (B1).
    func contentCard() -> some View {
        background(Theme.Surface.contentCard, in: Theme.Radius.cardShape)
    }

    /// A page's column of content, no wider than `maxWidth` and centred in
    /// whatever is wider (B-14): on an iPad the rows, cards and tables ran
    /// the width of the screen. A no-op on an iPhone, which is narrower
    /// than the cap. Backgrounds drawn outside it (a team colour, the
    /// grouped page) stay full-bleed; only the column is capped.
    func readableContentWidth(_ maxWidth: CGFloat = Theme.readableWidth) -> some View {
        frame(maxWidth: maxWidth)
            .frame(maxWidth: .infinity)
    }

    /// Draws a hand-rolled scrim layer (a team-colour wash, a dimmed crest)
    /// at `opacity`, raised under Increase Contrast and made opaque under
    /// Reduce Transparency (X-5). System glass adapts by itself; this is for
    /// the layers it doesn't cover. Use in place of `.opacity(_:)`.
    func adaptiveScrim(_ opacity: Double) -> some View {
        modifier(AdaptiveScrim(opacity: opacity))
    }

    /// `adaptiveScrim(_:)` for a scrim that deepens across the view: masks
    /// the view (a colour, usually) to a linear gradient through `stops`,
    /// each adapted the way a flat scrim is (X-5). Opaque throughout under
    /// Reduce Transparency.
    func adaptiveGradientScrim(
        _ stops: [Theme.ScrimStop],
        startPoint: UnitPoint = .top,
        endPoint: UnitPoint = .bottom
    ) -> some View {
        modifier(AdaptiveGradientScrim(stops: stops, startPoint: startPoint, endPoint: endPoint))
    }

    /// The loading pulse for a placeholder shape (X-6): between
    /// `Theme.Placeholder`'s floor and peak, or still under Reduce Motion.
    func placeholderPulse() -> some View {
        modifier(PlaceholderPulse())
    }

    /// The view as a placeholder for itself until its data loads (D-7):
    /// its real layout over placeholder data, redacted, pulsing as the
    /// skeleton blocks do. VoiceOver hears "Loading" rather than the
    /// placeholder data.
    func loadingPlaceholder() -> some View {
        redacted(reason: .placeholder)
            .placeholderPulse()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text("Loading"))
    }

    /// `.animation(animation, value:)`, or no animation under Reduce Motion
    /// (`Theme.Motion.animation(_:reduceMotion:)`). Use in place of
    /// `.animation(_:value:)` for anything that moves.
    func motionAnimation(_ animation: Animation, value: some Equatable) -> some View {
        modifier(MotionAnimation(animation: animation, value: value))
    }

    /// A score `Text` whose digits roll when `value` changes, or cross-fade
    /// under Reduce Motion (G-5, X-12, LA-3). `value` is the score, or both
    /// sides' scores summed for a scoreline.
    func scoreTransition(value: Double) -> some View {
        modifier(ScoreTransition(value: value))
    }

    /// Marks a card as where the sheet it opens zooms from (X-13). Pair
    /// with `zoomTransition(sourceID:in:)` on the sheet's content.
    func zoomSource(id: some Hashable, in namespace: Namespace.ID) -> some View {
        matchedTransitionSource(id: id, in: namespace)
    }

    /// A sheet that zooms out of the card marked `zoomSource(id:in:)` with
    /// `sourceID`, and back into it on close (X-13). The system's slide up
    /// under Reduce Motion.
    func zoomTransition<ID: Hashable>(sourceID: ID, in namespace: Namespace.ID) -> some View {
        modifier(ZoomTransition(sourceID: sourceID, namespace: namespace))
    }

    /// Stands `Theme.LaunchAccessibility.current`'s Increase Contrast in
    /// for the system's in the environment below. For the app's root view
    /// only; changes nothing unless a UI test set the launch key.
    func launchAccessibilityOverrides() -> some View {
        let increaseContrast = Theme.LaunchAccessibility.current.increaseContrast
        // `_colorSchemeContrast` is SwiftUI's own setter for the value,
        // the one previews use to show Increase Contrast.
        return transformEnvironment(\._colorSchemeContrast) { contrast in
            if increaseContrast { contrast = .increased }
        }
    }

    /// Text and symbols in the ink that reads on `team`'s colour: its
    /// alternate colour when that reaches 4.5:1, otherwise white or black,
    /// whichever contrasts more (G-3).
    func teamInk(on team: TeamRef) -> some View {
        foregroundStyle(TeamColors.ink(on: team))
    }

    /// Text and symbols in white or black, whichever reads on `backgroundHex`.
    func teamInk(onHex backgroundHex: String) -> some View {
        foregroundStyle(Color(hexString: TeamColors.inkHex(on: backgroundHex)))
    }

    /// Sets text as an eyebrow (`Theme.Typography.eyebrow`): 12 heavy,
    /// uppercase and tracked. The colour is the caller's: the metadata
    /// grey on a card, a hero's secondary ink over a team colour.
    func eyebrowStyle() -> some View {
        font(Theme.Typography.eyebrow)
            .textCase(.uppercase)
            .tracking(Theme.Typography.eyebrowTracking)
    }

    /// Sets text as a hero's figure (`Theme.Typography.display(size:)`):
    /// `base` points at the default text size (56 unless given), growing
    /// and shrinking with Dynamic Type as a large title does.
    func displayFont(_ base: CGFloat = Theme.Typography.displaySize) -> some View {
        modifier(DisplayFont(base: base))
    }

    /// Sets text as a screen's title (`Theme.Typography.screenTitle`), a
    /// step larger at regular width (`regularScreenTitleSize`).
    func screenTitleFont() -> some View {
        modifier(ScreenTitleFont())
    }
}

private struct DisplayFont: ViewModifier {
    @ScaledMetric private var size: CGFloat

    init(base: CGFloat) {
        _size = ScaledMetric(wrappedValue: base, relativeTo: .largeTitle)
    }

    func body(content: Content) -> some View {
        content
            .font(Theme.Typography.display(size: size))
    }
}

private struct ScreenTitleFont: ViewModifier {
    @Environment(\.horizontalSizeClass) private var sizeClass
    @ScaledMetric(relativeTo: .largeTitle) private var regularSize: CGFloat = Theme.Typography.regularScreenTitleSize

    func body(content: Content) -> some View {
        content
            .font(sizeClass == .regular ? Theme.Typography.title(size: regularSize) : Theme.Typography.screenTitle)
    }
}

/// The accessibility settings the primitives here adapt to: the system's,
/// or the ones a UI test stood in at launch (`Theme.LaunchAccessibility`).
/// Outside this file only for `withAnimation` around imperative changes,
/// through `Theme.Motion.animation(_:reduceMotion:)`.
struct AdaptiveSettings: DynamicProperty {
    @Environment(\.colorSchemeContrast) var contrast
    @Environment(\.accessibilityReduceTransparency) private var systemReduceTransparency
    @Environment(\.accessibilityReduceMotion) private var systemReduceMotion

    var reduceTransparency: Bool {
        systemReduceTransparency || Theme.LaunchAccessibility.current.reduceTransparency
    }

    var reduceMotion: Bool {
        systemReduceMotion || Theme.LaunchAccessibility.current.reduceMotion
    }

    /// Low Power Mode, as it was when the view last drew: read, not
    /// observed, which is enough to hold the ambient light still.
    var lowPower: Bool {
        ProcessInfo.processInfo.isLowPowerModeEnabled || Theme.LaunchAccessibility.current.lowPower
    }

    /// How strongly to draw the ambient light
    /// (`Theme.ambientIntensity(contrast:reduceTransparency:reduceMotion:lowPower:)`).
    var ambientIntensity: Double {
        Theme.ambientIntensity(
            contrast: contrast,
            reduceTransparency: reduceTransparency,
            reduceMotion: reduceMotion,
            lowPower: lowPower
        )
    }
}

private struct AdaptiveScrim: ViewModifier {
    let opacity: Double

    private var settings = AdaptiveSettings()

    init(opacity: Double) {
        self.opacity = opacity
    }

    func body(content: Content) -> some View {
        content
            .opacity(Theme.scrimOpacity(opacity, contrast: settings.contrast, reduceTransparency: settings.reduceTransparency))
    }
}

private struct AdaptiveGradientScrim: ViewModifier {
    let stops: [Theme.ScrimStop]
    let startPoint: UnitPoint
    let endPoint: UnitPoint

    private var settings = AdaptiveSettings()

    init(stops: [Theme.ScrimStop], startPoint: UnitPoint, endPoint: UnitPoint) {
        self.stops = stops
        self.startPoint = startPoint
        self.endPoint = endPoint
    }

    func body(content: Content) -> some View {
        let adapted = Theme.scrimStops(stops, contrast: settings.contrast, reduceTransparency: settings.reduceTransparency)
        return content
            .mask {
                LinearGradient(
                    stops: adapted.map { Gradient.Stop(color: .black.opacity($0.opacity), location: $0.location) },
                    startPoint: startPoint,
                    endPoint: endPoint
                )
            }
    }
}

private struct PlaceholderPulse: ViewModifier {
    private var settings = AdaptiveSettings()

    @State private var raised = false

    func body(content: Content) -> some View {
        content
            .opacity(Theme.Placeholder.opacity(raised: raised, reduceMotion: settings.reduceMotion))
            .onAppear {
                // Still under Reduce Motion: nothing to animate.
                guard !settings.reduceMotion else { return }
                withAnimation(Theme.Placeholder.pulse) {
                    raised = true
                }
            }
    }
}

private struct MotionAnimation<Value: Equatable>: ViewModifier {
    let animation: Animation
    let value: Value

    private var settings = AdaptiveSettings()

    init(animation: Animation, value: Value) {
        self.animation = animation
        self.value = value
    }

    func body(content: Content) -> some View {
        content
            .animation(Theme.Motion.animation(animation, reduceMotion: settings.reduceMotion), value: value)
    }
}

private struct ScoreTransition: ViewModifier {
    let value: Double

    private var settings = AdaptiveSettings()

    init(value: Double) {
        self.value = value
    }

    func body(content: Content) -> some View {
        // The score changes outside any animation (a poll, a push), and a
        // content transition needs one to play.
        content
            .contentTransition(Theme.Motion.scoreTransition(value: value, reduceMotion: settings.reduceMotion))
            .animation(Theme.Motion.scoreAnimation(reduceMotion: settings.reduceMotion), value: value)
    }
}

private struct ZoomTransition<ID: Hashable>: ViewModifier {
    let sourceID: ID
    let namespace: Namespace.ID

    private var settings = AdaptiveSettings()

    init(sourceID: ID, namespace: Namespace.ID) {
        self.sourceID = sourceID
        self.namespace = namespace
    }

    @ViewBuilder
    func body(content: Content) -> some View {
        if settings.reduceMotion {
            content
                .navigationTransition(.automatic)
        } else {
            content
                .navigationTransition(.zoom(sourceID: sourceID, in: namespace))
        }
    }
}

extension TeamColors {
    /// WCAG AA for body text.
    static let minimumInkContrast = 4.5

    /// The ink for text on `backgroundHex`: `alternate` when it reaches
    /// `minimumInkContrast`, otherwise white or black, whichever contrasts
    /// more. One of white and black always clears 4.5:1, so the result does.
    static func inkHex(on backgroundHex: String, alternate: String? = nil) -> String {
        if let alternate, let ratio = contrastRatio(alternate, backgroundHex), ratio >= minimumInkContrast {
            return alternate
        }
        let white = contrastRatio("FFFFFF", backgroundHex) ?? 21
        let black = contrastRatio("000000", backgroundHex) ?? 1
        return white >= black ? "FFFFFF" : "000000"
    }

    /// The ink `View.teamInk(on:)` draws in, for views that hand it down or
    /// mix it with other styles: legible on `fillHex(for: team)`.
    static func ink(on team: TeamRef) -> Color {
        Color(hexString: inkHex(on: fillHex(for: team), alternate: team.alternateColorHex))
    }
}

// MARK: - Ambient light

extension Theme {
    /// The light a team colour throws: the hero's deeper foot, the faint
    /// field on the page beneath it, and the tints of the chrome and tiles
    /// that sit on it. Every colour is derived in OKLCH from the team's
    /// fill (`TeamColors.fillHex(for:)`), so a red and a navy are treated
    /// alike, and comes back as six hex digits. Pure, and shared with the
    /// widget; the views that draw them are the app's.
    enum Ambient {
        /// The neutral ground the page field fades into: the grouped
        /// background in light mode, black in dark.
        static let lightGroundHex = "F2F2F7"
        static let darkGroundHex = "000000"

        /// How far down the page the top glow gives way to the page field,
        /// and the page field to the neutral ground, in points.
        static let glowDepth: CGFloat = 120
        static let fieldDepth: CGFloat = 480
        /// How deep the theme's field runs on a screen with no hero.
        static let themeFieldDepth: CGFloat = 240
        /// A theme field's strength beside a team's (1).
        static let themeIntensity = 0.6

        /// The lightness band every team tile sits in in dark mode, so a
        /// navy stays visible on black and a red doesn't outshine it.
        static let darkTileBand: ClosedRange<Double> = 0.44...0.50

        static func groundHex(scheme: ColorScheme) -> String {
            scheme == .dark ? darkGroundHex : lightGroundHex
        }

        /// The colour a hero or a tile deepens to at its foot: `fill`
        /// darkened by 0.08 of lightness in light mode; by 0.12, and a
        /// little greyer, in dark. Light comes from darkening because a
        /// fill has little room to lighten under white ink
        /// (`TeamColors.maxLift`). Where `ink` (the fill's own, by default)
        /// would no longer read on the darker colour, as black ink on a
        /// mid grey would not, the foot is `fill` itself.
        static func heroFoot(fill: String, scheme: ColorScheme, ink: String? = nil) -> String {
            let foot = scheme == .dark
                ? TeamColors.shiftingLightness(fill, by: -0.12, chromaScale: 0.85)
                : TeamColors.shiftingLightness(fill, by: -0.08)
            let inkHex = ink ?? TeamColors.inkHex(on: fill)
            guard let ratio = TeamColors.contrastRatio(inkHex, foot), ratio >= TeamColors.minimumInkContrast else {
                return fill
            }
            return foot
        }

        /// The faint tint of the page under a team's hero: nearly white in
        /// light mode, nearly black in dark, with a trace of the team's hue.
        /// `intensity` (`Theme.ambientIntensity`) scales the chroma; below
        /// full strength the light field is paler still, as Increase
        /// Contrast asks.
        static func pageField(fill: String, scheme: ColorScheme, intensity: Double = 1) -> String {
            let strength = min(max(intensity, 0), 1)
            if scheme == .dark {
                return TeamColors.field(fill, lightness: 0.15, maxChroma: 0.050 * strength)
            }
            return TeamColors.field(fill, lightness: strength < 1 ? 0.97 : 0.955, maxChroma: 0.030 * strength)
        }

        /// The stronger tint at the very top of the page, where the hero's
        /// light lands; it fades to `pageField` within `glowDepth`.
        static func topGlow(fill: String, scheme: ColorScheme, intensity: Double = 1) -> String {
            let strength = min(max(intensity, 0), 1)
            if scheme == .dark {
                return TeamColors.field(fill, lightness: 0.30, maxChroma: 0.100 * strength)
            }
            return TeamColors.field(fill, lightness: strength < 1 ? 0.95 : 0.93, maxChroma: 0.050 * strength)
        }

        /// The colour the page starts in under a hero, which the hero's own
        /// foot must meet: the top glow in light mode, where the page rises
        /// over the hero with rounded corners; the page field in dark,
        /// where the hero fades into the page with no seam.
        static func pageTop(fill: String, scheme: ColorScheme, intensity: Double = 1) -> String {
            scheme == .dark
                ? pageField(fill: fill, scheme: scheme, intensity: intensity)
                : topGlow(fill: fill, scheme: scheme, intensity: intensity)
        }

        /// The field behind a screen with no hero (Search, Settings), from
        /// the brand theme's accent: paler and shallower than a team's.
        static func themeField(accent: String, scheme: ColorScheme, intensity: Double = 1) -> String {
            let strength = min(max(intensity, 0), 1) * themeIntensity
            if scheme == .dark {
                return TeamColors.field(accent, lightness: 0.22, maxChroma: 0.080 * strength)
            }
            return TeamColors.field(accent, lightness: 0.95, maxChroma: 0.040 * strength)
        }

        /// A team tile's fill: the team colour in light mode; in dark mode
        /// the same hue and chroma inside `darkTileBand`.
        static func tileFill(fill: String, scheme: ColorScheme) -> String {
            scheme == .dark ? TeamColors.clampingLightness(fill, to: darkTileBand) : fill
        }

        /// The tint of glass chrome over a team colour (a bar button, a
        /// hero chip): the fill a quarter of the way to black, so the
        /// glyph on it keeps its contrast. Never an ink tint: a white wash
        /// on a red lowers a white glyph's contrast.
        static func chipTint(fill: String) -> String {
            TeamColors.mixHex(fill, toward: "000000", by: 0.25)
        }

        /// The colour a hero's one button is filled with: white or black,
        /// whichever the hero's text is.
        static func buttonFill(fill: String) -> String {
            TeamColors.inkHex(on: fill)
        }

        /// The label on a hero's button: the team colour, deepened on a
        /// white button (to a lightness of 0.5 at most) or lifted on a
        /// black one, until it reads at 4.5:1.
        static func buttonLabel(fill: String) -> String {
            let button = buttonFill(fill: fill)
            let onWhite = button == "FFFFFF"
            var label = onWhite ? TeamColors.clampingLightness(fill, to: 0...0.5) : fill
            for _ in 0..<40 {
                if let ratio = TeamColors.contrastRatio(label, button), ratio >= TeamColors.minimumInkContrast {
                    return label
                }
                label = TeamColors.shiftingLightness(label, by: onWhite ? -0.02 : 0.02)
            }
            return onWhite ? "000000" : "FFFFFF"
        }

        /// The chroma an opponent's glow is drawn at full strength up to,
        /// and the chroma from which it is at its weakest.
        static let calmGlowChroma = 0.12
        static let vividGlowChroma = 0.18
        /// A vivid opponent's glow strength (a calm one's is 1).
        static let vividGlowStrength = 0.62

        /// How strongly an opponent's colour glows behind its crest on a
        /// two-team hero: 1 for a calm colour (a navy), falling to
        /// `vividGlowStrength` for a vivid one (a bright green), which
        /// would otherwise fight the hero's own colour. The glow's size
        /// shrinks with it (`opponentGlowScale(strength:)`).
        static func opponentGlowStrength(opponent: String) -> Double {
            guard let color = TeamColors.oklch(hex: opponent) else { return 0 }
            let share = (color.chroma - calmGlowChroma) / (vividGlowChroma - calmGlowChroma)
            return 1 - min(max(share, 0), 1) * (1 - vividGlowStrength)
        }

        /// The glow's size at `strength`, beside its full size: three
        /// quarters at its weakest.
        static func opponentGlowScale(strength: Double) -> Double {
            let share = (min(max(strength, vividGlowStrength), 1) - vividGlowStrength) / (1 - vividGlowStrength)
            return 0.75 + 0.25 * share
        }

        /// The colour an opponent glows in: its own, darkened until `ink`
        /// (the hero's text, which sits on the glow beside the opponent's
        /// crest) reads on it at 4.5:1. A light ink only: under dark ink
        /// the glow's dark veil would take the text with it, so there is
        /// no glow (`nil`), as for a colour that isn't one.
        static func opponentGlow(opponent: String, ink: String = "FFFFFF") -> String? {
            guard TeamColors.oklch(hex: opponent) != nil,
                  let inkLuminance = TeamColors.relativeLuminance(hex: ink), inkLuminance > 0.5
            else { return nil }
            var glow = opponent
            for _ in 0..<50 {
                if let ratio = TeamColors.contrastRatio(ink, glow), ratio >= TeamColors.minimumInkContrast {
                    return glow
                }
                glow = TeamColors.shiftingLightness(glow, by: -0.02)
            }
            return "000000"
        }
    }

    /// The opacity of secondary text on a hero (an eyebrow, a countdown's
    /// units, the opponent's name, a meta line, a chip's text): 0.85 of the
    /// ink, raised in steps of 0.05 to the lowest that still reads at 4.5:1
    /// on `fill`. White at 0.85 on the Chiefs' red is 3.7:1 and needs full
    /// strength, so there the hierarchy is size and weight alone. `ink` is
    /// the fill's own white or black unless given.
    static func heroSecondaryOpacity(fill: String, ink: String? = nil) -> Double {
        let inkHex = ink ?? TeamColors.inkHex(on: fill)
        for opacity in [0.85, 0.9, 0.95] {
            let composite = TeamColors.compositeHex(inkHex, over: fill, opacity: opacity)
            if let ratio = TeamColors.contrastRatio(composite, fill), ratio >= TeamColors.minimumInkContrast {
                return opacity
            }
        }
        return 1
    }

    /// How strongly the ambient light is drawn, given the accessibility
    /// settings: none under Reduce Transparency, which gets the flat fills
    /// and the plain grouped page; half under Increase Contrast, where the
    /// hero is one flat fill and the page field paler; otherwise full.
    /// Reduce Motion and Low Power Mode hold the light still without
    /// dimming it. Pure so it can be unit-tested.
    static func ambientIntensity(
        contrast: ColorSchemeContrast,
        reduceTransparency: Bool,
        reduceMotion: Bool,
        lowPower: Bool
    ) -> Double {
        if reduceTransparency { return 0 }
        return contrast == .increased ? 0.5 : 1
    }

    /// Whether the ambient light may move (a live game's drift): not under
    /// Reduce Motion, Low Power Mode or Reduce Transparency.
    static func ambientMoves(reduceTransparency: Bool, reduceMotion: Bool, lowPower: Bool) -> Bool {
        !(reduceTransparency || reduceMotion || lowPower)
    }

    /// The opacity of the 1 pt rim drawn around custom glass chrome in its
    /// glyph's ink: none by default, where the glass draws its own edge;
    /// full under Increase Contrast.
    static func chromeStrokeOpacity(contrast: ColorSchemeContrast) -> Double {
        contrast == .increased ? 1 : 0
    }

    /// How far a hero has collapsed under its bar, 0 at rest to 1 once
    /// `heroHeight - barHeight` has scrolled away. `offset` is the scroll
    /// view's content offset, 0 at rest and negative on a pull. A hero no
    /// taller than its bar has nothing to collapse: 0 until it scrolls,
    /// then 1.
    static func heroCollapseProgress(offset: CGFloat, heroHeight: CGFloat, barHeight: CGFloat) -> CGFloat {
        let travel = heroHeight - barHeight
        guard travel > 0 else { return offset > 0 ? 1 : 0 }
        return min(max(offset / travel, 0), 1)
    }

    /// The opacity of the compact title that takes over in the bar as the
    /// hero collapses: it fades in over the last quarter of the collapse,
    /// or under Reduce Motion switches at nine tenths (animate the change
    /// with `Motion.reducedFade`). Pure so it can be unit-tested.
    static func heroCompactOpacity(progress: CGFloat, reduceMotion: Bool) -> CGFloat {
        if reduceMotion { return progress >= 0.9 ? 1 : 0 }
        return min(max((progress - 0.75) / 0.25, 0), 1)
    }
}

extension Theme {
    /// Every colour a hero in a team's fill is drawn in, for one colour
    /// scheme: the fill and its foot, the colour the page beneath starts
    /// in, the ink and how faint secondary text may go, the tints of the
    /// glass chips and bar buttons on it, and its one button. Derived once
    /// so the hero, its chrome and the page under it can't disagree.
    /// Hex strings, so it is pure and can be unit-tested.
    struct HeroPalette: Equatable, Sendable {
        /// The team's own colour, as given.
        let teamFillHex: String
        /// The hero's colour at its top: `teamFillHex`, except in dark mode
        /// for a fill light enough to take black ink (a yellow, a white),
        /// which is deepened until white ink reads, so the hero can fade
        /// into the dark page under it.
        let fillHex: String
        /// The colour the hero deepens to at its foot (`Ambient.heroFoot`);
        /// `fillHex` again when the hero is flat.
        let footHex: String
        /// The colour the page under the hero starts in (`Ambient.pageTop`),
        /// which a dark-mode hero fades into.
        let pageTopHex: String
        /// Text and symbols on the hero: white or black, whichever reads.
        let inkHex: String
        /// The opacity of secondary text in `inkHex`
        /// (`Theme.heroSecondaryOpacity`), judged on the hero's lightest or
        /// darkest colour, whichever is harder on the ink.
        let secondaryOpacity: Double
        /// The tint of glass chrome on the hero (`Ambient.chipTint`).
        let chipTintHex: String
        /// The tint of the selected chip: `chipTintHex` a step towards its
        /// ink, or away from it where the ink would no longer read.
        let chipSelectedHex: String
        /// Text and symbols on either chip tint.
        let chipInkHex: String
        /// The hero's one button (`Ambient.buttonFill`) and its label
        /// (`Ambient.buttonLabel`).
        let buttonHex: String
        let buttonLabelHex: String
        /// The opponent's glow on a two-team hero, where there is one
        /// (`Ambient.opponentGlow`), and its strength
        /// (`Ambient.opponentGlowStrength`).
        let opponentGlowHex: String?
        let opponentGlowStrength: Double
        /// Whether this is the dark scheme's palette.
        let isDark: Bool
        /// Whether the hero is one flat fill: under Reduce Transparency or
        /// Increase Contrast (`Theme.ambientIntensity` below 1).
        let isFlat: Bool

        /// The fill of a hero with no team colour to take (one that isn't
        /// six hex digits): the near-black every brand theme's dark icon
        /// sits on.
        static let neutralFillHex = "0E1016"

        /// - Parameters:
        ///   - fillHex: the team's colour (`TeamColors.fillHex(for:)`).
        ///   - opponentHex: the other side's colour on a two-team hero.
        ///   - scheme: the colour scheme on screen.
        ///   - intensity: `Theme.ambientIntensity(…)`; 1 by default.
        init(fillHex: String, opponentHex: String? = nil, scheme: ColorScheme, intensity: Double = 1) {
            let fillHex = TeamColors.relativeLuminance(hex: fillHex) == nil ? Self.neutralFillHex : fillHex
            let dark = scheme == .dark
            let flat = intensity < 1
            var fill = fillHex
            if dark, TeamColors.inkHex(on: fill) == "000000" {
                fill = TeamColors.clampingLightness(fill, to: 0...0.5)
                for _ in 0..<25 {
                    if let ratio = TeamColors.contrastRatio("FFFFFF", fill), ratio >= TeamColors.minimumInkContrast { break }
                    fill = TeamColors.shiftingLightness(fill, by: -0.02)
                }
            }
            let ink = TeamColors.inkHex(on: fill)
            let foot = flat ? fill : Ambient.heroFoot(fill: fill, scheme: scheme, ink: ink)
            let tint = Ambient.chipTint(fill: fill)
            let chipInk = TeamColors.inkHex(on: tint)
            // A step towards the ink where the ink still reads on it; a
            // tint with no room for that steps away from the ink instead.
            var selected = TeamColors.mixHex(tint, toward: chipInk == "FFFFFF" ? "000000" : "FFFFFF", by: 0.22)
            for share in [0.22, 0.16, 0.1] {
                let candidate = TeamColors.mixHex(tint, toward: chipInk, by: share)
                if let ratio = TeamColors.contrastRatio(chipInk, candidate), ratio >= TeamColors.minimumInkContrast {
                    selected = candidate
                    break
                }
            }
            let glow = flat ? nil : opponentHex.flatMap { Ambient.opponentGlow(opponent: $0, ink: ink) }

            teamFillHex = fillHex
            self.fillHex = fill
            footHex = foot
            pageTopHex = intensity <= 0
                ? Ambient.groundHex(scheme: scheme)
                : Ambient.pageTop(fill: fillHex, scheme: scheme, intensity: intensity)
            inkHex = ink
            secondaryOpacity = max(
                Theme.heroSecondaryOpacity(fill: fill, ink: ink),
                Theme.heroSecondaryOpacity(fill: foot, ink: ink)
            )
            chipTintHex = tint
            chipSelectedHex = selected
            chipInkHex = chipInk
            buttonHex = Ambient.buttonFill(fill: fill)
            buttonLabelHex = Ambient.buttonLabel(fill: fill)
            opponentGlowHex = glow
            opponentGlowStrength = glow == nil ? 0 : Ambient.opponentGlowStrength(opponent: opponentHex ?? "")
            isDark = dark
            isFlat = flat
        }
    }
}

extension Theme.Palette {
    /// A brand theme's accent in each appearance, as hex: what the link
    /// colour is clamped from. `classic` is the asset catalog's
    /// `AccentColor`, with its Increase Contrast variants.
    struct LinkAccent: Equatable, Sendable {
        let lightHex: String
        let darkHex: String
        let lightHighContrastHex: String?
        let darkHighContrastHex: String?

        /// Six hex digits each, with or without a leading `#`.
        init(lightHex: String, darkHex: String, lightHighContrastHex: String? = nil, darkHighContrastHex: String? = nil) {
            self.lightHex = Self.digits(lightHex)
            self.darkHex = Self.digits(darkHex)
            self.lightHighContrastHex = lightHighContrastHex.map(Self.digits)
            self.darkHighContrastHex = darkHighContrastHex.map(Self.digits)
        }

        private static func digits(_ hex: String) -> String {
            String(hex.trimmingCharacters(in: .whitespacesAndNewlines).trimmingPrefix("#"))
        }

        static let classic = LinkAccent(
            lightHex: "0051BA",
            darkHex: "4C8DF6",
            lightHighContrastHex: "003D8F",
            darkHighContrastHex: "7FB0FF"
        )
    }

    /// What a link sits on. `page` covers the page (plain, grouped or
    /// team-tinted) and the content cards on it; `inset` is a block nested
    /// in a card, which in dark mode is the lightest surface there is and
    /// needs a paler link.
    enum LinkSurface: Hashable, Sendable, CaseIterable {
        case page
        case inset
    }

    /// WCAG AA for a link's text, and AAA under Increase Contrast.
    static let linkMinimumContrast = 4.5
    static let linkIncreasedContrast = 7.0

    /// The strongest tint a light page takes (a top glow at its deepest),
    /// which a link on the page must still read on.
    static let lightTintFloorHex = "FFDBDA"

    /// The surfaces a link on `surface` must clear, as hex.
    static func linkSurfaceHexes(scheme: ColorScheme, surface: LinkSurface) -> [String] {
        switch (scheme == .dark, surface) {
        case (false, _): ["FFFFFF", "F2F2F7", lightTintFloorHex]
        case (true, .page): ["000000", "1C1C1E"]
        case (true, .inset): ["2C2C2E"]
        }
    }

    /// The link colour for a theme's accent: the accent itself where it
    /// reads at 4.5:1 on every surface a link sits on (7:1 under Increase
    /// Contrast); else the theme's own Increase Contrast accent where that
    /// does; else the accent moved towards black in light mode, or white
    /// in dark, until it does. Classic: 0051BA light, 4C8DF6 dark, 7FB0FF
    /// on the dark inset. The system's blue failed AA at link sizes.
    static func linkHex(
        accent: LinkAccent,
        scheme: ColorScheme,
        contrast: ColorSchemeContrast = .standard,
        surface: LinkSurface = .page
    ) -> String {
        let dark = scheme == .dark
        let increased = contrast == .increased
        let surfaces = linkSurfaceHexes(scheme: scheme, surface: surface)
        let minimum = increased ? linkIncreasedContrast : linkMinimumContrast
        func clears(_ hex: String) -> Bool {
            surfaces.allSatisfy { (TeamColors.contrastRatio(hex, $0) ?? 0) >= minimum }
        }
        let standard = dark ? accent.darkHex : accent.lightHex
        let highContrast = dark ? accent.darkHighContrastHex : accent.lightHighContrastHex
        let base = increased ? (highContrast ?? standard) : standard
        if clears(base) { return base }
        if let highContrast, clears(highContrast) { return highContrast }
        let target = dark ? "FFFFFF" : "000000"
        for step in 1...40 {
            let candidate = TeamColors.mixHex(base, toward: target, by: Double(step) / 40)
            if clears(candidate) { return candidate }
        }
        return target
    }

    /// `linkHex(accent:scheme:contrast:surface:)` as a colour that follows
    /// the appearance and Increase Contrast, for code with no brand theme
    /// to read (the widget) or that needs a `Color`. In the app, text
    /// takes `Theme.Palette.link`, which follows the reader's theme.
    static func linkColor(accent: LinkAccent = .classic, surface: LinkSurface = .page) -> Color {
        let light = hexColor(linkHex(accent: accent, scheme: .light, contrast: .standard, surface: surface))
        let dark = hexColor(linkHex(accent: accent, scheme: .dark, contrast: .standard, surface: surface))
        let lightHigh = hexColor(linkHex(accent: accent, scheme: .light, contrast: .increased, surface: surface))
        let darkHigh = hexColor(linkHex(accent: accent, scheme: .dark, contrast: .increased, surface: surface))
        return Color(uiColor: UIColor { traits in
            let high = traits.accessibilityContrast == .high
            if traits.userInterfaceStyle == .dark { return high ? darkHigh : dark }
            return high ? lightHigh : light
        })
    }
}

extension Theme.HeroPalette {
    var fill: Color { Color(hexString: fillHex) }
    var foot: Color { Color(hexString: footHex) }
    var pageTop: Color { Color(hexString: pageTopHex) }
    var ink: Color { Color(hexString: inkHex) }
    /// `ink` at `secondaryOpacity`: eyebrows, units, the opponent's name,
    /// meta lines.
    var secondaryInk: Color { Color(hexString: inkHex, opacity: secondaryOpacity) }
    var chipTint: Color { Color(hexString: chipTintHex) }
    var chipSelected: Color { Color(hexString: chipSelectedHex) }
    var chipInk: Color { Color(hexString: chipInkHex) }
    var button: Color { Color(hexString: buttonHex) }
    var buttonLabel: Color { Color(hexString: buttonLabelHex) }
    var opponentGlow: Color? { opponentGlowHex.map { Color(hexString: $0) } }
    /// The scheme a bar over the hero takes so its own items and the
    /// status bar read on `fillHex`: dark under white ink.
    var barScheme: ColorScheme { inkHex == "FFFFFF" ? .dark : .light }
}

extension Theme {
    /// A team tile's colours for one colour scheme: its fill
    /// (`Ambient.tileFill`), the foot its gradient deepens to, and the ink
    /// that reads on both.
    struct TilePalette: Equatable, Sendable {
        let fillHex: String
        let footHex: String
        let inkHex: String

        /// - Parameters:
        ///   - fillHex: the team's colour (`TeamColors.fillHex(for:)`).
        ///   - scheme: the colour scheme on screen.
        ///   - intensity: `Theme.ambientIntensity(…)`; below 1 the tile is
        ///     one flat fill.
        init(fillHex: String, scheme: ColorScheme, intensity: Double = 1) {
            let teamFill = TeamColors.relativeLuminance(hex: fillHex) == nil ? HeroPalette.neutralFillHex : fillHex
            let fill = Ambient.tileFill(fill: teamFill, scheme: scheme)
            let ink = TeamColors.inkHex(on: fill)
            self.fillHex = fill
            inkHex = ink
            footHex = intensity < 1 ? fill : Ambient.heroFoot(fill: fill, scheme: scheme, ink: ink)
        }

        var fill: Color { Color(hexString: fillHex) }
        var foot: Color { Color(hexString: footHex) }
        var ink: Color { Color(hexString: inkHex) }
    }
}

// MARK: - Sheet close button

/// The glass `xmark` that closes a sheet (D-1, P-2), for a sheet's top
/// trailing overlay or a trailing toolbar item. Dismisses the presenting
/// sheet unless given an `action`. 44 pt square, labelled for VoiceOver.
struct SheetCloseButton: View {
    var action: (() -> Void)?

    @Environment(\.dismiss) private var dismiss

    init(action: (() -> Void)? = nil) {
        self.action = action
    }

    var body: some View {
        Button {
            if let action {
                action()
            } else {
                dismiss()
            }
        } label: {
            Image(systemName: "xmark")
                .font(.body.weight(.semibold))
                .foregroundStyle(.primary)
                .frame(width: 44, height: 44)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .glassChrome(in: Circle(), interactive: true)
        .accessibilityLabel("Close")
    }
}

#Preview {
    let team = TeamCatalog.seeded(league: .mensCollegeBasketball, espnID: "2305")!
    VStack(spacing: Theme.Spacing.l) {
        Text("Section title").font(Theme.Typography.sectionTitle)
        Text("102").font(Theme.Typography.statFigure)
        Text(team.displayName)
            .font(Theme.Typography.cardTitle)
            .teamInk(on: team)
            .padding(Theme.Spacing.m)
            .background(team.color, in: Theme.Radius.innerShape)
        Text("Chrome")
            .padding(.horizontal, Theme.Spacing.l)
            .padding(.vertical, Theme.Spacing.s)
            .glassChrome(tint: team.color, interactive: true)
        SheetCloseButton {}
    }
    .padding(Theme.Spacing.xl)
    .background(Theme.Surface.content)
}


// MARK: - Temporary bisecting switches (diagnostic branch only)

enum Diag {
    static let flags: Set<String> = Set(
        (ProcessInfo.processInfo.environment["MYTEAMS_DIAG"] ?? "")
            .split(separator: ",").map(String.init)
    )
    static func on(_ flag: String) -> Bool { flags.contains(flag) }
}

extension View {
    /// Applies `transform` unless the launch named `flag`.
    @ViewBuilder
    func unlessDiag<V: View>(_ flag: String, @ViewBuilder _ transform: (Self) -> V) -> some View {
        if Diag.on(flag) { self } else { transform(self) }
    }

    /// Applies `transform` only when the launch named `flag`.
    @ViewBuilder
    func ifDiag<V: View>(_ flag: String, @ViewBuilder _ transform: (Self) -> V) -> some View {
        if Diag.on(flag) { transform(self) } else { self }
    }
}
