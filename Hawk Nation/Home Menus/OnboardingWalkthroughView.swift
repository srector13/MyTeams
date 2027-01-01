//
//  OnboardingWalkthroughView.swift
//  myTeams
//
//  Created by Stephen Rector on 10/10/26.
//  Copyright © 2026 Stephen Rector. All rights reserved.
//

import SwiftUI

/// The first-launch walkthrough: a few pages that show what the app does,
/// before the theme step (`ThemeOnboarding`) and, for a reader who follows
/// no team yet, the teams step (`OnboardingTeamsStep`) that end the flow.
///
/// It has no flag of its own. It is offered whenever the theme step is
/// (`ThemeOnboarding.isPending`), so an install that predates the flow, or
/// has finished it, sees neither.
enum OnboardingWalkthrough {
    /// A page of the walkthrough, in order. The game page leads: it shows
    /// Home's Next Up hero as the reader will see it (O1).
    enum Page: Int, CaseIterable, Identifiable, Sendable {
        case schedule
        case roster
        case stats

        var id: Self { self }

        /// One-based, as the page indicator counts.
        var number: Int { rawValue + 1 }

        var headline: String {
            switch self {
            case .schedule: "Never Miss a Game"
            case .roster: "Know Your Roster"
            case .stats: "Follow the Numbers"
            }
        }

        var caption: String {
            switch self {
            case .schedule: "A countdown to your team's next game, live scores while it's on, and the final when it ends."
            case .roster: "Browse every player on your team, with numbers and positions."
            case .stats: "Player and team stats, from leaders to box scores."
            }
        }

        var accessibilityIdentifier: String { "onboarding.walkthrough.page.\(number)" }

        /// The page after this one; `nil` on the last.
        var next: Page? { Page(rawValue: rawValue + 1) }

        var isLast: Bool { next == nil }

        /// The button below the page: Next, or Get Started on the last
        /// page, which hands off to the theme step.
        var buttonTitle: String { isLast ? "Get Started" : "Next" }

        var buttonIdentifier: String {
            isLast ? "onboarding.walkthrough.getStarted" : "onboarding.walkthrough.next"
        }
    }

    /// Where the flow is: a walkthrough page, the theme step after them,
    /// or the teams step after that.
    enum Step: Hashable, Sendable {
        case walkthrough(Page)
        case theme
        case teams

        /// Where the flow opens.
        static let first = Step.walkthrough(.schedule)

        /// The page shown, or `nil` on the theme and teams steps.
        var page: Page? {
            if case .walkthrough(let page) = self { page } else { nil }
        }

        /// After Next or Get Started: the next page, or the theme step
        /// after the last; after the theme step, the teams step, which the
        /// flow offers only to a reader following no team
        /// (`needsTeamsStep(followedCount:)`). The teams step finishes the
        /// flow itself.
        var advanced: Step {
            switch self {
            case .walkthrough(let page): page.next.map(Step.walkthrough) ?? .theme
            case .theme, .teams: .teams
            }
        }

        /// After Skip: from the pages, straight to the theme step, which
        /// can be skipped in its turn, on to the teams step.
        var skipped: Step {
            switch self {
            case .walkthrough: .theme
            case .theme, .teams: .teams
            }
        }
    }

    // MARK: The band

    /// How much of the screen, from its top, the band behind a page's
    /// sketch covers: a little over half, so the sketch leads and the
    /// words under it still fit.
    static let bandShare: CGFloat = 0.55

    /// How much of the theme's accent the band's near-black base takes.
    /// Never more than half: white ink reads at 4.5:1 or better on any
    /// accent mixed that far in.
    static let bandAccentShare = 0.45

    /// The band's height on a screen `screenHeight` tall, bars included.
    static func bandHeight(screenHeight: CGFloat) -> CGFloat {
        max(screenHeight, 0) * bandShare
    }

    /// The band's colour for a theme's accent, as six hex digits: the
    /// neutral hero's near-black (`Theme.HeroPalette.neutralFillHex`)
    /// tinted with the accent, as Home's hero is with no game to feature.
    static func bandFillHex(accentHex: String) -> String {
        TeamColors.mixHex(Theme.HeroPalette.neutralFillHex, toward: accentHex, by: bandAccentShare)
    }

    /// Whether the flow goes on to the teams step after the theme step:
    /// only with no team followed. Favorites restored from iCloud, or set
    /// by a UI test's launch (`FavoritesStore.launchFavoritesKey`), end the
    /// flow at the theme step, as before the teams step existed.
    static func needsTeamsStep(followedCount: Int) -> Bool {
        followedCount == 0
    }
}

/// Onboarding's last step, "Pick Your Teams" (O5): the team picker
/// (`TeamBrowserView`, given its `onboarding`), whose Done stays disabled
/// until a team is picked. What the step says, and that rule.
enum OnboardingTeamsStep {
    static let title = "Pick Your Teams"
    static let caption = "Choose at least one. Each gets its own tab with its schedule, roster, standings and news."
    /// Under Done while it's disabled.
    static let disabledNote = "Done stays greyed out until you pick a team."

    /// Whether Done can finish onboarding: one team picked at least.
    static func canFinish(pickedCount: Int) -> Bool {
        pickedCount >= 1
    }

    /// "Done", then "Done · 1 team", "Done · 2 teams" as teams are picked.
    static func doneTitle(pickedCount: Int) -> String {
        switch pickedCount {
        case ..<1: "Done"
        case 1: "Done · 1 team"
        default: "Done · \(pickedCount) teams"
        }
    }
}

/// The first-launch sheet: the walkthrough's pages, then the theme step
/// (`ThemeOnboardingView`), then, with no team followed yet, the teams
/// step (`TeamBrowserView` in onboarding), after which it marks the flow
/// complete and Home shows the picks. Not dismissable by a swipe, so
/// leaving is always through the last step.
///
/// Tinted in the theme as it's chosen, so its buttons and checks are never
/// the system's blue (O3).
struct OnboardingFlowView: View {
    /// Called once the flow is finished or skipped, after it is marked
    /// complete (`ThemeOnboarding.complete`).
    let onFinish: () -> Void

    @State private var step = OnboardingWalkthrough.Step.first
    @AppStorage(BrandTheme.storageKey) private var theme: BrandTheme = .classic
    private var settings = AdaptiveSettings()

    init(onFinish: @escaping () -> Void) {
        self.onFinish = onFinish
    }

    var body: some View {
        Group {
            switch step {
            case .walkthrough:
                OnboardingWalkthroughView(
                    page: Binding(
                        get: { step.page ?? .schedule },
                        set: { step = .walkthrough($0) }
                    ),
                    onNext: { move(to: step.advanced) },
                    onSkip: { move(to: step.skipped) }
                )
                .transition(transition)
            case .theme:
                ThemeOnboardingView(onFinish: { finishTheme() })
                    .transition(transition)
            case .teams:
                TeamBrowserView(onboarding: TeamBrowserView.OnboardingTeams(
                    onDone: { finish() },
                    onSkip: { finish() }
                ))
                .transition(transition)
            }
        }
        .interactiveDismissDisabled()
        .tint(theme.swatchColor)
        .environment(\.brandTheme, theme)
    }

    /// Each step slides in after the last, as one more page would; under
    /// Reduce Motion it just takes its place.
    private var transition: AnyTransition {
        settings.reduceMotion
            ? .identity
            : .asymmetric(insertion: .move(edge: .trailing), removal: .move(edge: .leading))
    }

    private func move(to next: OnboardingWalkthrough.Step) {
        withAnimation(Theme.Motion.animation(Theme.Motion.stateChange, reduceMotion: settings.reduceMotion)) {
            step = next
        }
    }

    /// After the theme's Continue or Skip: the teams step for a reader
    /// following none, the end of the flow otherwise.
    private func finishTheme() {
        if OnboardingWalkthrough.needsTeamsStep(followedCount: FavoritesStore.shared.teamIDs.count) {
            move(to: .teams)
        } else {
            finish()
        }
    }

    /// Marks the flow complete for good, which closes the sheet.
    private func finish() {
        ThemeOnboarding.complete()
        onFinish()
    }
}

/// The walkthrough's pages: swiped through, or stepped with Next; Get
/// Started on the last, and Skip throughout, move on to the theme step.
///
/// Each page's sketch sits on one band of the theme's colour across the
/// top of the screen, under the bar too (`OnboardingWalkthrough.bandShare`),
/// as a hero does; its words are on the page beneath, which rises over
/// the band's foot. The band stays put while the pages turn.
struct OnboardingWalkthroughView: View {
    @Binding var page: OnboardingWalkthrough.Page
    let onNext: () -> Void
    let onSkip: () -> Void

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.brandTheme) private var brandTheme
    @Environment(\.horizontalSizeClass) private var sizeClass
    private var settings = AdaptiveSettings()

    init(page: Binding<OnboardingWalkthrough.Page>, onNext: @escaping () -> Void, onSkip: @escaping () -> Void) {
        _page = page
        self.onNext = onNext
        self.onSkip = onSkip
    }

    /// The band's colours: the neutral hero's, in the theme being tried.
    private var palette: Theme.HeroPalette {
        Theme.HeroPalette(
            fillHex: OnboardingWalkthrough.bandFillHex(accentHex: brandTheme.accentHex(scheme: colorScheme)),
            scheme: colorScheme,
            intensity: settings.ambientIntensity
        )
    }

    var body: some View {
        let palette: Theme.HeroPalette = self.palette
        let margin: CGFloat = Theme.Layout.screenMargin(sizeClass)
        NavigationStack {
            GeometryReader { proxy in
                pages(in: proxy, palette: palette)
            }
            .background(Theme.Surface.content)
            .safeAreaBar(edge: .bottom) {
                VStack(spacing: Theme.Grid.x3) {
                    // The page dots are drawn here (`WalkthroughPageDots`):
                    // the system's current dot vanished on the light page
                    // (O2).
                    WalkthroughPageDots(current: page)

                    OnboardingActionButton(page.buttonTitle, identifier: page.buttonIdentifier) {
                        onNext()
                    }
                }
                .padding(.horizontal, margin)
                .padding(.top, Theme.Grid.x1)
                .padding(.bottom, Theme.Grid.x2)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    // In the band's ink, not the accent, which is the
                    // band's own hue.
                    Button("Skip", action: onSkip)
                        .tint(palette.ink)
                        .accessibilityIdentifier("onboarding.walkthrough.skip")
                }
            }
            // The bar is over the band, so it takes the band's scheme.
            .toolbarColorScheme(palette.barScheme, for: .navigationBar)
            .navigationBarTitleDisplayMode(.inline)
        }
    }

    /// The pages over the band. `proxy` measures the room between the bar
    /// and the action below, and the bars' own heights, which together
    /// are the screen the band takes its share of.
    private func pages(in proxy: GeometryProxy, palette: Theme.HeroPalette) -> some View {
        let insets: EdgeInsets = proxy.safeAreaInsets
        let screenHeight: CGFloat = proxy.size.height + insets.top + insets.bottom
        let bandHeight: CGFloat = OnboardingWalkthrough.bandHeight(screenHeight: screenHeight)
        // In light mode the page rises over the band's foot with rounded
        // corners, so the band runs on under them; in dark mode it ends
        // where the page starts, having faded into it.
        let backdropHeight: CGFloat = bandHeight + (palette.isDark ? 0 : Theme.Radius.page)
        // What the band leaves a sketch, below the bar.
        let sketchHeight: CGFloat = max(bandHeight - insets.top, 0)
        let pageHeight: CGFloat = proxy.size.height
        return TabView(selection: $page) {
            ForEach(OnboardingWalkthrough.Page.allCases) { page in
                WalkthroughPageView(
                    page: page,
                    isCurrent: page == self.page,
                    sketchHeight: sketchHeight,
                    pageHeight: pageHeight,
                    palette: palette
                )
                .tag(page)
            }
        }
        .tabViewStyle(.page(indexDisplayMode: .never))
        .background {
            HeroBackdrop(palette: palette)
                .frame(height: backdropHeight)
                .frame(maxHeight: .infinity, alignment: .top)
                .ignoresSafeArea()
        }
    }
}

/// Onboarding's one action per step (Next, Get Started, Continue, Done):
/// a full-width capsule of prominent glass in the theme's accent, its
/// label in the ink that reads on that accent
/// (`BrandTheme.accentInkHex(scheme:)`). 48 pt tall, growing with the
/// text. Disable it from outside, as any button.
struct OnboardingActionButton: View {
    private let title: String
    private let identifier: String
    private let action: @MainActor () -> Void

    @Environment(\.brandTheme) private var brandTheme
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.isEnabled) private var isEnabled
    @ScaledMetric(relativeTo: .body) private var height: CGFloat = Theme.Layout.Control.full

    init(_ title: String, identifier: String, action: @escaping @MainActor () -> Void) {
        self.title = title
        self.identifier = identifier
        self.action = action
    }

    var body: some View {
        let ink = Color(hexString: brandTheme.accentInkHex(scheme: colorScheme))
        Button(action: action) {
            Text(title)
                .font(Theme.Typography.action)
                // Disabled, the system greys the capsule: its own label
                // colour reads there, the accent's ink might not.
                .foregroundStyle(isEnabled ? AnyShapeStyle(ink) : AnyShapeStyle(.secondary))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .buttonStyle(.glassProminent)
        .buttonBorderShape(.capsule)
        .tint(Color(hexString: brandTheme.accentHex(scheme: colorScheme)))
        .frame(height: height)
        .accessibilityIdentifier(identifier)
    }
}

/// The walkthrough's page indicator: the current page a dark capsule, the
/// others grey dots, legible on the light page and the dark alike (O2).
/// One element to VoiceOver, "Page 1 of 3"; the pages swipe as before.
private struct WalkthroughPageDots: View {
    let current: OnboardingWalkthrough.Page

    var body: some View {
        HStack(spacing: Theme.Grid.x1) {
            ForEach(OnboardingWalkthrough.Page.allCases) { page in
                Capsule()
                    .fill(page == current ? Color.primary : Color(uiColor: .systemGray2))
                    .frame(width: page == current ? Theme.Grid.x3 : Theme.Grid.x1, height: Theme.Grid.x1)
            }
        }
        .motionAnimation(Theme.Motion.stateChange, value: current)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Page \(current.number) of \(OnboardingWalkthrough.Page.allCases.count)")
    }
}

// MARK: - Page

/// One page: a sketch of the screen it's about, centred on the band, over
/// its headline and caption on the page beneath. The sketch is
/// decorative; the words say what it shows.
private struct WalkthroughPageView: View {
    let page: OnboardingWalkthrough.Page
    /// Whether the page is the one in view, which starts its sketch's
    /// motion.
    let isCurrent: Bool
    /// The band's height below the bar: the room the sketch is centred in.
    let sketchHeight: CGFloat
    /// The page's own height, between the bar and the action below.
    let pageHeight: CGFloat
    /// The band's colours, which the page under it takes its light from.
    let palette: Theme.HeroPalette

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.horizontalSizeClass) private var sizeClass

    /// The widest the sketch and the words run: a phone's width, or a
    /// little more where there is room for it.
    private var columnWidth: CGFloat {
        sizeClass == .regular ? 480 : 384
    }

    var body: some View {
        let margin: CGFloat = Theme.Layout.screenMargin(sizeClass)
        // Scrolls only when the text is too large to fit; then the page
        // rises over the band, as a page does over its hero.
        ScrollView {
            VStack(spacing: 0) {
                sketch
                    .frame(maxWidth: columnWidth)
                    // A picture of the app: it keeps its proportions at
                    // the largest text sizes, where the words still grow.
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
                    .accessibilityHidden(true)
                    .padding(.horizontal, margin)
                    .padding(.vertical, Theme.Grid.x2)
                    .frame(maxWidth: .infinity, minHeight: sketchHeight)

                words
                    .frame(maxWidth: columnWidth)
                    .padding(.horizontal, margin)
                    .padding(.vertical, Theme.Grid.x3)
                    .frame(maxWidth: .infinity, minHeight: max(pageHeight - sketchHeight, 0), alignment: .top)
                    .background {
                        pageField
                    }
            }
        }
        .scrollBounceBehavior(.basedOnSize)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(page.accessibilityIdentifier)
    }

    private var words: some View {
        VStack(spacing: Theme.Grid.x1) {
            Text(page.headline)
                .screenTitleFont()
                .foregroundStyle(Color.primary)
                .accessibilityAddTraits(.isHeader)
            Text(page.caption)
                .font(Theme.Typography.body)
                .foregroundStyle(Theme.Palette.metadata)
        }
        .multilineTextAlignment(.center)
    }

    /// The page under the band. In dark mode the band has faded into its
    /// own page colour, so the page starts in it and there is no seam. In
    /// light mode the page rises over the band with rounded corners, on
    /// the theme's own faint field, where the caption's grey still reads.
    @ViewBuilder
    private var pageField: some View {
        if colorScheme == .dark {
            AmbientPage(.team(fillHex: palette.teamFillHex))
        } else {
            AmbientPage(.theme)
        }
    }

    /// The game page's hero on its own team colour, as Home draws it; the
    /// others' sketches on a content card, as a team page's sections are.
    /// Each with a faint rim, which sets a dark card off from the band.
    @ViewBuilder
    private var sketch: some View {
        switch page {
        case .schedule:
            NextUpSketch()
                .overlay { sketchRim }
        case .roster:
            RosterSketch()
                .padding(Theme.Layout.cardPadding)
                .contentCard()
                .overlay { sketchRim }
        case .stats:
            StatsSketch(isCurrent: isCurrent)
                .padding(Theme.Layout.cardPadding)
                .contentCard()
                .overlay { sketchRim }
        }
    }

    private var sketchRim: some View {
        Theme.Radius.cardShape
            .strokeBorder(Color.white.opacity(0.25), lineWidth: 1)
    }
}

// MARK: - Sketches

/// The teams the sketches show: the app's own catalog (`TeamCatalog`), so
/// their crests draw from the bundle, offline, as the reader's will.
private enum SketchTeams {
    /// The Next Up hero's team.
    static let chiefs = TeamCatalog.seeded(league: .nfl, espnID: "12")
    /// The roster's and stats' team.
    static let jayhawks = TeamCatalog.seeded(league: .mensCollegeBasketball, espnID: "2305")
    /// The hero's opponent, as ESPN lists it: its crest loads, and is
    /// kept, as any opponent's does (`TeamLogo`).
    static let chargers = TeamRef(
        league: .nfl,
        espnID: "24",
        displayName: "Los Angeles Chargers",
        shortName: "Chargers",
        abbreviation: "LAC",
        location: "Los Angeles",
        colorHex: "0080C6",
        alternateColorHex: "FFC20E",
        logoURL: URL(string: "https://a.espncdn.com/i/teamlogos/nfl/500/lac.png"),
        logoDarkURL: nil,
        logoAsset: nil
    )
}

/// Home's Next Up hero as it looks (O1): the team's colour with the
/// opponent's light behind its crest (`HeroBackdrop`), both crests cut out
/// on it (`CutoutCrest`), the countdown between them, the start and
/// channel beneath. Every word in the colour's ink, never the accent (F2).
private struct NextUpSketch: View {
    private struct Unit: Identifiable, Sendable {
        let value: String
        let label: String
        var id: String { label }
    }

    private static let countdown = [
        Unit(value: "2", label: "Days"),
        Unit(value: "4", label: "Hrs"),
        Unit(value: "18", label: "Min"),
    ]

    @ScaledMetric(relativeTo: .title3) private var crestSize: CGFloat = Theme.Layout.Crest.l
    private var settings = AdaptiveSettings()

    init() {}

    var body: some View {
        if let team = SketchTeams.chiefs {
            // The light appearance's hero in either: a picture of the
            // app, which the band behind it already sets off.
            let palette = Theme.HeroPalette(
                fillHex: TeamColors.fillHex(for: team),
                opponentHex: SketchTeams.chargers.colorHex,
                scheme: .light,
                intensity: settings.ambientIntensity
            )
            VStack(spacing: Theme.Grid.x2) {
                HeroEyebrow("Next up")

                HStack(alignment: .center, spacing: Theme.Grid.x1) {
                    side(team, onHex: palette.fillHex)
                    countdownFigures
                    side(SketchTeams.chargers, onHex: palette.fillHex)
                }

                Text("Sun · 8:25 PM · CBS")
                    .font(Theme.Typography.metadata)
                    .heroSecondaryInk()
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, Theme.Grid.x3)
            .padding(.horizontal, Theme.Layout.cardPadding)
            .heroPalette(palette)
            .background {
                // The opponent's crest sits lower in this card than in a
                // full hero, and its light with it.
                HeroBackdrop(palette: palette, glowEdge: .trailing, glowAnchor: UnitPoint(x: 1.04, y: 0.45))
            }
            .clipShape(Theme.Radius.cardShape)
        }
    }

    private var countdownFigures: some View {
        HStack(spacing: Theme.Grid.x1) {
            ForEach(Self.countdown) { unit in
                VStack(spacing: 0) {
                    Text(unit.value)
                        .font(Theme.Typography.figure)
                    Text(unit.label)
                        .eyebrowStyle()
                        .heroSecondaryInk()
                }
            }
        }
        .lineLimit(1)
        .layoutPriority(1)
    }

    private func side(_ team: TeamRef, onHex: String) -> some View {
        VStack(spacing: Theme.Grid.half) {
            CutoutCrest(team: team, size: crestSize, onHex: onHex)
            // A picture's label: it shrinks rather than truncates.
            Text(team.shortName)
                .font(Theme.Typography.rowEmphasized)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity)
    }
}

/// A sketch's heading, as a section's on a team's page: the team's crest,
/// where it has one, or the section's symbol.
private struct SketchHeader: View {
    let title: String
    let systemImage: String
    var team: TeamRef?

    @ScaledMetric(relativeTo: .title2) private var crestSize: CGFloat = Theme.Layout.Crest.s

    var body: some View {
        HStack(spacing: Theme.Grid.x1) {
            if let team {
                TeamLogo(team: team, size: crestSize)
            } else {
                Image(systemName: systemImage)
                    .foregroundStyle(Theme.Palette.link)
            }
            Text(title)
                .foregroundStyle(Color.primary)
            Spacer(minLength: 0)
        }
        .font(Theme.Typography.sectionTitle)
    }
}

/// The roster: a few player rows under the team's crest, number badge,
/// name and position.
private struct RosterSketch: View {
    private struct Player: Identifiable {
        let number: String
        let name: String
        let position: String
        var id: String { number }
    }

    private static let players = [
        Player(number: "3", name: "Jordan Carter", position: "Guard"),
        Player(number: "11", name: "Malik Brooks", position: "Forward"),
        Player(number: "24", name: "Eli Thompson", position: "Center"),
        Player(number: "32", name: "Ty Reynolds", position: "Guard"),
    ]

    @Environment(\.brandTheme) private var brandTheme

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Grid.x1) {
            SketchHeader(title: "Roster", systemImage: "person.3.fill", team: SketchTeams.jayhawks)

            ForEach(Self.players) { player in
                HStack(spacing: Theme.Grid.x1) {
                    Text(player.number)
                        .font(Theme.Typography.label)
                        .foregroundStyle(Theme.Palette.link)
                        .frame(width: Theme.Grid.x4, height: Theme.Grid.x4)
                        .background(brandTheme.accentColor.opacity(0.15), in: Circle())

                    VStack(alignment: .leading, spacing: Theme.Grid.textPair) {
                        Text(player.name)
                            .font(Theme.Typography.headline)
                            .foregroundStyle(Color.primary)
                        Text(player.position)
                            .font(Theme.Typography.metadata)
                            .foregroundStyle(Theme.Palette.metadata)
                    }
                    .lineLimit(1)

                    Spacer(minLength: 0)

                    Image(systemName: "chevron.right")
                        .font(Theme.Typography.label)
                        .foregroundStyle(.tertiary)
                }
            }
        }
    }
}

/// Stats: a player's line over team bars that fill in as the page comes
/// into view, or are full at once under Reduce Motion.
private struct StatsSketch: View {
    let isCurrent: Bool

    private struct Figure: Identifiable {
        let value: String
        let label: String
        var id: String { label }
    }

    private struct Bar: Identifiable {
        let label: String
        let value: String
        let fraction: CGFloat
        var id: String { label }
    }

    private static let figures = [
        Figure(value: "18.4", label: "PTS"),
        Figure(value: "7.2", label: "REB"),
        Figure(value: "4.1", label: "AST"),
    ]

    private static let bars = [
        Bar(label: "Field Goal %", value: "48.2%", fraction: 0.48),
        Bar(label: "3-Point %", value: "37.5%", fraction: 0.375),
        Bar(label: "Free Throw %", value: "76.9%", fraction: 0.77),
    ]

    @Environment(\.brandTheme) private var brandTheme
    private var settings = AdaptiveSettings()
    /// Whether the bars have filled in.
    @State private var revealed = false

    init(isCurrent: Bool) {
        self.isCurrent = isCurrent
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Grid.x2) {
            SketchHeader(title: "Stats", systemImage: "chart.bar.fill", team: SketchTeams.jayhawks)

            HStack(spacing: Theme.Grid.x1) {
                ForEach(Self.figures) { figure in
                    VStack(spacing: Theme.Grid.textPair) {
                        Text(figure.value)
                            .font(Theme.Typography.figure)
                            .foregroundStyle(Color.primary)
                        Text(figure.label)
                            .font(Theme.Typography.label)
                            .foregroundStyle(Theme.Palette.metadata)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, Theme.Grid.x1)
                    .background(Theme.Surface.insetCard, in: Theme.Radius.innerShape)
                }
            }

            ForEach(Self.bars) { bar in
                VStack(alignment: .leading, spacing: Theme.Grid.half) {
                    HStack {
                        Text(bar.label)
                            .font(Theme.Typography.metadata)
                            .foregroundStyle(Color.primary)
                        Spacer(minLength: Theme.Grid.x1)
                        Text(bar.value)
                            .font(Theme.Typography.label)
                            .foregroundStyle(Theme.Palette.metadata)
                    }
                    Capsule()
                        .fill(Color(uiColor: .tertiarySystemFill))
                        .frame(height: Theme.Grid.x1)
                        .overlay(alignment: .leading) {
                            GeometryReader { proxy in
                                Capsule()
                                    .fill(brandTheme.accentColor)
                                    .frame(width: proxy.size.width * (revealed ? bar.fraction : 0))
                            }
                        }
                }
            }
        }
        .onChange(of: isCurrent, initial: true) { _, isCurrent in
            guard isCurrent || settings.reduceMotion, !revealed else { return }
            withAnimation(Theme.Motion.animation(.snappy.delay(0.15), reduceMotion: settings.reduceMotion)) {
                revealed = true
            }
        }
    }
}

#Preview {
    OnboardingFlowView {}
}
