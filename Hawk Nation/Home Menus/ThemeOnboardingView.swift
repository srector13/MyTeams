//
//  ThemeOnboardingView.swift
//  myTeams
//
//  Created by Stephen Rector on 10/10/26.
//  Copyright © 2026 Stephen Rector. All rights reserved.
//

import SwiftUI

/// The first-launch theme step: whether to offer it, decided once at launch
/// and stored under `completedKey`.
///
/// Offered once, on a fresh install. An install that predates the step (one
/// the app has already written its favorites or settings to) is marked
/// complete without being asked, and keeps `classic`. Finishing or skipping
/// the step marks it complete too; it is never offered again after that.
@MainActor
enum ThemeOnboarding {
    /// Set, true, once the step has been finished, skipped, or passed over
    /// for an install that predates it.
    static let completedKey = "onboarding.themeStep.completed"

    #if DEBUG
    /// The launch-environment key UI tests set to see the step: `"1"`
    /// offers it whatever is stored, anything else marks it complete. A UI
    /// test launch without it (one that sets
    /// `FavoritesStore.launchFavoritesKey`) never sees the step. Read only
    /// in Debug builds.
    static let launchKey = "MYTEAMS_ONBOARDING"
    #endif

    /// Whether the step is still to be offered.
    static func isPending(in defaults: UserDefaults = .standard) -> Bool {
        !defaults.bool(forKey: completedKey)
    }

    /// Marks the step complete, for good.
    static func complete(in defaults: UserDefaults = .standard) {
        defaults.set(true, forKey: completedKey)
    }

    /// Whether the app has run on this install before the step existed: it
    /// has written its favorites (or the mark that it loaded them), or a
    /// setting. Read before `FavoritesStore` first loads, which writes that
    /// mark on a fresh install too.
    static func isExistingInstall(defaults: UserDefaults = .standard, sharedDefaults: UserDefaults) -> Bool {
        SharedContainer.appHasWritten(to: sharedDefaults)
            || SharedContainer.appHasWritten(to: defaults)
            || defaults.object(forKey: AppAppearance.storageKey) != nil
            || BrandTheme.retiredStorageKeys.contains { defaults.object(forKey: $0) != nil }
    }

    /// At launch, before anything reads the favorites: drops the retired
    /// brand settings, and marks the step complete for an install that
    /// predates it (and, in Debug, for UI-test launches that didn't ask
    /// for it).
    static func prepare(
        defaults: UserDefaults = .standard,
        isExistingInstall: Bool,
        environment: [String: String] = ProcessInfo.processInfo.environment
    ) {
        BrandTheme.removeRetiredSettings(from: defaults)
        #if DEBUG
        if let value = environment[launchKey] {
            defaults.set(value != "1", forKey: completedKey)
            return
        }
        if environment[FavoritesStore.launchFavoritesKey] != nil {
            complete(in: defaults)
            return
        }
        #endif
        if isExistingInstall {
            complete(in: defaults)
        }
    }
}

/// The first-launch theme step: the logo, then the same palette grid as
/// Settings (`ThemePicker`), each tile with its logo, accent and app icon.
/// A tap applies the theme's accent and logo at once, and the page's field
/// cross-fades to the theme's (`ThemeFieldBackdrop`); the iOS app icon
/// (`AppIconSwitcher`), which iOS confirms with an alert, changes once, on
/// Continue.
///
/// Laid out as the walkthrough's pages are: everything centred, the
/// headline as a screen's title, one action below.
///
/// Two ways on: Continue keeps the theme picked; Skip puts back `classic`.
/// Either hands back to the flow (`OnboardingFlowView`), which offers the
/// teams step next or, with teams already followed, marks the flow
/// complete (`ThemeOnboarding.complete`). Not dismissable by a swipe, so
/// leaving is always one of the two.
struct ThemeOnboardingView: View {
    /// Called on Continue or Skip, after the choice is stored.
    let onFinish: () -> Void

    @AppStorage(BrandTheme.storageKey) private var theme: BrandTheme = .classic

    @Environment(\.horizontalSizeClass) private var sizeClass

    var body: some View {
        let margin: CGFloat = Theme.Layout.screenMargin(sizeClass)
        NavigationStack {
            ScrollView {
                VStack(spacing: Theme.Layout.sectionGap) {
                    VStack(spacing: Theme.Grid.x2) {
                        BrandLogoMark()
                            .frame(width: BrandLogo.inline)
                            .accessibilityHidden(true)

                        VStack(spacing: Theme.Grid.x1) {
                            Text("Pick Your Theme")
                                .screenTitleFont()
                                .foregroundStyle(Color.primary)
                                .accessibilityAddTraits(.isHeader)
                            Text("Choose the colors for the app, the myTeams logo and your app icon. You can change it any time in Settings.")
                                .font(Theme.Typography.body)
                                .foregroundStyle(Theme.Palette.metadata)
                        }
                        .multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity)

                    ThemePicker(selection: $theme, identifierPrefix: "onboarding.theme")

                    Text(ThemePicker.iconNote)
                        .font(Theme.Typography.metadata)
                        .foregroundStyle(Theme.Palette.metadata)
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                }
                .padding(.horizontal, margin)
                .padding(.top, Theme.Grid.x2)
                .padding(.bottom, Theme.Grid.x3)
            }
            // The field of the theme on show, as each is tried.
            .background {
                ThemeFieldBackdrop(theme: theme)
            }
            // Always reachable, however far the grid scrolls.
            .safeAreaBar(edge: .bottom) {
                OnboardingActionButton("Continue", identifier: "onboarding.theme.continue") {
                    let chosen = theme
                    Task {
                        await AppIconSwitcher.apply(chosen)
                    }
                    finish()
                }
                .padding(.horizontal, margin)
                .padding(.top, Theme.Grid.x1)
                .padding(.bottom, Theme.Grid.x2)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Skip") {
                        theme = .classic
                        Task {
                            await AppIconSwitcher.apply(.classic)
                        }
                        finish()
                    }
                    .accessibilityIdentifier("onboarding.theme.skip")
                }
            }
            .navigationBarTitleDisplayMode(.inline)
        }
        .interactiveDismissDisabled()
    }

    /// The flow, not this step, marks onboarding complete: the sheet
    /// closes the moment the flag is set (`MyTeamsApp`), and a teams step
    /// may follow.
    private func finish() {
        onFinish()
    }
}

#Preview {
    ThemeOnboardingView {}
}
