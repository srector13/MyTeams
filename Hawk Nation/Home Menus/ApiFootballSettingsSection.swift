//
//  ApiFootballSettingsSection.swift
//  myTeams
//
//  Created by Stephen Rector on 10/7/26.
//  Copyright © 2026 Stephen Rector. All rights reserved.
//

import SwiftUI

/// Settings → API-Football: the reader's own key, checked once on save and
/// kept in the Keychain, and the toggle that lets it find soccer photos
/// ESPN and Wikimedia Commons lack (`ApiFootballHeadshotStore`), and what
/// the key has done today. The key is never shown again, only its last
/// four characters.
struct ApiFootballSettingsSection: View {
    private var settings: ApiFootballSettings { .shared }
    private var store: ApiFootballHeadshotStore { .shared }

    /// The key being typed or pasted; cleared once saved.
    @State private var draft = ""

    /// The reader's theme, whose link colour the section's own actions take.
    @Environment(\.brandTheme) private var brandTheme

    var body: some View {
        let hasKey: Bool = settings.hasKey
        let dashboard: URL? = ApiFootball.dashboardURL
        Section {
            if let suffix = settings.keySuffix {
                LabeledContent {
                    Text("•••• \(suffix)")
                        .foregroundStyle(Theme.Palette.metadata)
                } label: {
                    Text("Saved Key")
                }
                .listCardRow(.first)
                .accessibilityLabel("Saved key ending in \(suffix)")
                .accessibilityIdentifier("settings.apiFootball.savedKey")
            }

            SecureField(hasKey ? "Replace API key" : "Paste API key", text: $draft)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                // The card's top unless the saved key's row is above it.
                .listCardRow(settings.keySuffix == nil ? .first : .middle)
                .accessibilityIdentifier("settings.apiFootball.keyField")

            Button("Save Key") {
                let key = draft
                Task {
                    await settings.save(key)
                    if case .accepted = settings.probe { draft = "" }
                }
            }
            .tint(Theme.Palette.linkColor(accent: brandTheme.linkAccent))
            .disabled(ApiFootballKey.normalized(draft) == nil || settings.probe == .checking)
            .listCardRow(.middle)
            .accessibilityHint("Checks the key with API-Football, then keeps it in the Keychain.")
            .accessibilityIdentifier("settings.apiFootball.save")

            probeRow

            if hasKey {
                Button("Clear Key", role: .destructive) {
                    draft = ""
                    settings.clear()
                }
                .listCardRow(.middle)
                .accessibilityIdentifier("settings.apiFootball.clear")
            }

            Toggle("Use API for missing photos", isOn: Binding(
                get: { settings.isEnabled },
                set: { settings.isEnabled = $0 }
            ))
            .disabled(!hasKey)
            // The card's foot only with no usage and no link under it.
            .listCardRow(hasKey || dashboard != nil ? .middle : .last)
            .accessibilityHint("Looks up soccer player photos ESPN and Wikimedia Commons don't have.")
            .accessibilityIdentifier("settings.apiFootball.enabled")

            if hasKey {
                let usage = store.usage
                VStack(alignment: .leading, spacing: Theme.Grid.textPair) {
                    Text("API-Football Usage")
                    Text(usage.summary)
                        .font(Theme.Typography.metadata)
                        .foregroundStyle(Theme.Palette.metadata)
                }
                .listCardRow(dashboard != nil ? .middle : .last)
                .accessibilityElement(children: .combine)
                .accessibilityIdentifier("settings.apiFootball.usage")
            }

            if let dashboard {
                Link(destination: dashboard) {
                    Label("Get a Free Key", systemImage: "safari")
                }
                .tint(Theme.Palette.linkColor(accent: brandTheme.linkAccent))
                .listCardRow(.last)
                .accessibilityHint("Opens dashboard.api-football.com.")
                .accessibilityIdentifier("settings.apiFootball.dashboard")
            }
        } header: {
            ListGroupHeader("API-Football")
                .accessibilityIdentifier("settings.apiFootball")
        } footer: {
            ListFootnote("Create a free account at dashboard.api-football.com: 100 requests a day, no card needed. Copy the API key from the dashboard and paste it above. The key stays on this device, in the Keychain, and the app uses at most \(ApiFootball.dailyRequestCap) requests a day.")
        }
    }

    @ViewBuilder
    private var probeRow: some View {
        switch settings.probe {
        case .idle:
            EmptyView()
        case .checking:
            HStack(spacing: Theme.Grid.x1) {
                ProgressView()
                Text("Checking key…")
                    .foregroundStyle(Theme.Palette.metadata)
            }
            .listCardRow(.middle)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("settings.apiFootball.status")
        case .accepted(let summary):
            // The words say it; the colour only echoes them.
            Label("Key saved. \(summary).", systemImage: "checkmark.circle.fill")
                .foregroundStyle(Theme.Outcome.win)
                .listCardRow(.middle)
                .accessibilityIdentifier("settings.apiFootball.status")
        case .failed(let message):
            Label(message, systemImage: "exclamationmark.triangle.fill")
                .foregroundStyle(Theme.Outcome.loss)
                .listCardRow(.middle)
                .accessibilityIdentifier("settings.apiFootball.status")
        }
    }
}
