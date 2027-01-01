//
//  ThemeSettingsView.swift
//  myTeams
//
//  Created by Stephen Rector on 10/10/26.
//  Copyright © 2026 Stephen Rector. All rights reserved.
//

import SwiftUI

/// The brand theme (`BrandTheme`): one grid of the designer's palettes, each
/// tile showing the theme's logo, accent and app icon. A tap applies all
/// three together.
///
/// Reached from Settings' Display section. The accent and logo change at
/// once, app-wide: the root reads the same key (`MyTeamsApp`). The app icon
/// changes through iOS (`AppIconSwitcher`), which confirms it with an alert
/// of its own, so it changes once, as the reader leaves the screen, rather
/// than with every tile tried.
///
/// The selected tile says which theme is on, so there's no row repeating
/// it (S3); the screen opens scrolled to that tile. The page takes the
/// field of the theme on show (`ThemeFieldBackdrop`).
struct ThemeSettingsView: View {
    @AppStorage(BrandTheme.storageKey) private var theme: BrandTheme = .classic
    /// Whether iOS refused the last icon change.
    @State private var iconFailed = false

    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Layout.headerToContent) {
                    // Primary ink: at the top of the theme's field the
                    // metadata grey is too faint.
                    Text("Accent & app icon")
                        .font(Theme.Typography.groupLabel)
                        .foregroundStyle(Color.primary)
                        .frame(minHeight: Theme.Layout.headerHeight, alignment: .leading)
                        .accessibilityAddTraits(.isHeader)
                        // The theme screen's marker for the UI tests, as the
                        // "Theme" row that used to repeat the title was.
                        .accessibilityIdentifier("settings.theme.current")

                    ThemePicker(selection: $theme, identifierPrefix: "settings.theme")

                    Text(ThemePicker.iconNote)
                        .font(Theme.Typography.metadata)
                        .foregroundStyle(Theme.Palette.metadata)
                        .padding(.top, Theme.Grid.x1)

                    if iconFailed {
                        Label("The app icon couldn't change, so the classic icon stays. The theme still applies in the app.", systemImage: "exclamationmark.triangle")
                            .font(Theme.Typography.metadata)
                            .foregroundStyle(Theme.Palette.metadata)
                            .padding(.top, Theme.Grid.x1)
                            .accessibilityIdentifier("settings.theme.iconFailed")
                    }
                }
                .padding(.horizontal, Theme.Layout.screenMargin(sizeClass))
                .padding(.bottom, Theme.Grid.x3)
            }
            // The field of the theme on show, as each is tried.
            .background {
                ThemeFieldBackdrop(theme: theme)
            }
            .onAppear {
                // Opens on the theme that's on, however far down the grid.
                proxy.scrollTo(theme, anchor: .center)
            }
        }
        .navigationTitle("Theme")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            // Shown again if the icon couldn't follow the theme last time.
            iconFailed = AppIconSwitcher.currentTheme != theme && !theme.isDefault
        }
        .onDisappear {
            Task {
                await AppIconSwitcher.apply(theme)
            }
        }
    }
}

/// The page behind a theme picker: `theme`'s own faint field over the top
/// of the screen, behind the bars too (`AmbientPage`), cross-fading to
/// each theme as it's tapped. Under Reduce Motion the new field takes the
/// old one's place at once.
struct ThemeFieldBackdrop: View {
    let theme: BrandTheme

    private var settings = AdaptiveSettings()

    /// How long one theme's field takes to give way to the next.
    static let fade: Animation = .easeInOut(duration: 0.3)

    init(theme: BrandTheme) {
        self.theme = theme
    }

    var body: some View {
        ZStack {
            // Under the two fields while they cross, so the page never
            // thins to what is behind it.
            Theme.Surface.content
            AmbientPage(.theme, rises: false)
                .environment(\.brandTheme, theme)
                // A field of its own per theme, so one fades out as the
                // next fades in.
                .id(theme)
                .transition(.opacity)
        }
        .animation(Theme.Motion.animation(Self.fade, reduceMotion: settings.reduceMotion), value: theme)
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

extension BrandTheme {
    /// The theme's accent for `scheme`, as six hex digits: what a button
    /// filled with the accent is tinted.
    func accentHex(scheme: ColorScheme) -> String {
        let accent = linkAccent
        return scheme == .dark ? accent.darkHex : accent.lightHex
    }

    /// The label on a button filled with the accent: white or black,
    /// whichever reads on it. A pale accent (gold, or any theme's in dark
    /// mode) takes black, where the system's white label would not read.
    func accentInkHex(scheme: ColorScheme) -> String {
        TeamColors.inkHex(on: accentHex(scheme: scheme))
    }
}

/// The brand themes as tiles, classic first: a tap picks one. Each tile
/// draws the theme's own logo (`BrandLogoMark`), its accent and a preview
/// of its app icon, with the theme's name in full-strength text; the
/// chosen one is ringed in its accent and checked (O4).
///
/// A lazy grid that grows with its container, so it can sit in a
/// `ScrollView` and scroll with it; nothing assumes the whole grid fits.
/// One column at accessibility text sizes, where two would squeeze the
/// names (A3). Each tile is identified by its theme, for
/// `ScrollViewProxy.scrollTo`. Shared by Settings (`ThemeSettingsView`)
/// and onboarding (`ThemeOnboardingView`).
struct ThemePicker: View {
    @Binding var selection: BrandTheme
    /// Each tile's accessibility identifier is this, a dot, and the
    /// theme's id.
    let identifierPrefix: String

    /// What changing the theme does to the app icon, said wherever the
    /// picker is.
    static let iconNote = "Changes the accent color and the myTeams logo right away. The app icon follows when you're done, and iOS confirms the change with a message of its own."

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private var columns: [GridItem] {
        dynamicTypeSize.isAccessibilitySize
            ? [GridItem(.flexible(), spacing: Theme.Layout.cardGap)]
            : [GridItem(.adaptive(minimum: 128, maximum: 200), spacing: Theme.Layout.cardGap)]
    }

    var body: some View {
        LazyVGrid(columns: columns, spacing: Theme.Layout.cardGap) {
            ForEach(BrandTheme.allCases) { theme in
                tile(theme)
                    .id(theme)
            }
        }
    }

    private func tile(_ theme: BrandTheme) -> some View {
        let selected = theme == selection
        return Button {
            selection = theme
        } label: {
            VStack(alignment: .leading, spacing: Theme.Grid.x1) {
                BrandLogoMark(theme: theme)
                    .frame(height: Theme.Grid.x6)
                    .frame(maxWidth: .infinity)
                    .padding(Theme.Grid.x1)
                    .background(Color(uiColor: .tertiarySystemFill), in: Theme.Radius.smallShape)

                HStack(spacing: Theme.Grid.x1) {
                    Image(theme.iconPreviewImageName(for: colorScheme))
                        .resizable()
                        .scaledToFit()
                        .frame(width: Theme.Layout.Crest.m, height: Theme.Layout.Crest.m)
                        .clipShape(Theme.Radius.smallShape)
                    Circle()
                        .fill(theme.swatchColor)
                        .frame(width: Theme.Grid.x2, height: Theme.Grid.x2)
                    Spacer(minLength: 0)
                    if selected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(Theme.Typography.action)
                            .symbolRenderingMode(.palette)
                            .foregroundStyle(.white, theme.swatchColor)
                            // A mark, not text: it keeps its size at the
                            // largest text sizes (A3).
                            .dynamicTypeSize(...DynamicTypeSize.xLarge)
                    }
                }

                // Full strength whether picked or not: the ring and the
                // check say which is picked, not a dimmed name (O4).
                Text(theme.title)
                    .font(Theme.Typography.rowEmphasized)
                    .foregroundStyle(Color.primary)
                    .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
            }
            // A tile's padding, so the blocks inside keep corners
            // concentric with its own.
            .padding(Theme.Grid.x1)
            .background(Theme.Surface.contentCard, in: Theme.Radius.innerShape)
            .overlay {
                Theme.Radius.innerShape
                    .strokeBorder(selected ? theme.swatchColor : Color.clear, lineWidth: 2)
            }
            .contentShape(Rectangle())
        }
        // A plain style, so the whole row isn't one tappable cell.
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(theme.title)
        .accessibilityAddTraits(.isButton)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .accessibilityIdentifier("\(identifierPrefix).\(theme.rawValue)")
    }
}

#Preview {
    NavigationStack {
        ThemeSettingsView()
    }
}
