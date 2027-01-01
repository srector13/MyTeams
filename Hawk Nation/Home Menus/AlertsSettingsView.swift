//
//  AlertsSettingsView.swift
//  myTeams
//
//  Created by Stephen Rector on 9/30/26.
//  Copyright © 2026 Stephen Rector. All rights reserved.
//

import ActivityKit
import SwiftUI
import UIKit

extension AlertsSettingsModel {
    /// The model over the real system: notification settings, ActivityKit
    /// and the Settings app.
    static func live() -> AlertsSettingsModel {
        AlertsSettingsModel(
            readPermission: { await ScoreAlertsPermissions.permission() },
            requestPermission: { await ScoreAlertsPermissions.requestIfNeeded() },
            readActivitiesEnabled: { ActivityAuthorizationInfo().areActivitiesEnabled },
            openSettings: {
                guard let url = URL(string: UIApplication.openSettingsURLString) else { return }
                UIApplication.shared.open(url)
            }
        )
    }
}

/// Which followed teams send game alerts, and whether the system lets them:
/// the notification permission, with a way to grant it from here, and Live
/// Activities; then which kinds of alert go out, and quiet hours
/// (`AlertPreferences`). Each team pushes to its own alerts
/// (`TeamAlertsView`, R-6): on or off, and the global kinds or its own.
///
/// Reached from Settings, so readers who never followed a new team (and so
/// were never prompted) can still turn alerts on. Drawn as Settings is:
/// each group's rows in one card on the brand theme's field.
struct AlertsSettingsView: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.brandTheme) private var brandTheme

    @State private var model = AlertsSettingsModel.live()
    @State private var teams: [TeamRef] = []

    /// A toggle's crest, which scales with the team name beside it (B-3).
    @ScaledMetric(relativeTo: .body) private var crestSize: CGFloat = Theme.Layout.Crest.s

    private var store: FavoritesStore { .shared }
    private var preferences: AlertPreferencesStore { .shared }

    var body: some View {
        let blocked = alertsBlocked
        let statuses: [TeamRef.ID: AlertsTeamRowStatus] = Dictionary(
            teams.map { team in
                (team.id, AlertsTeamRowStatus(kinds: store.alertKinds(for: team.id), blocked: blocked))
            },
            uniquingKeysWith: { first, _ in first }
        )
        // The teams that send alerts first (S2).
        let ordered: [TeamRef] = AlertsTeamRowStatus.onFirst(teams) { statuses[$0.id]?.isOn ?? true }
        let isMixed = Set(statuses.values.map(\.isOn)).count > 1
        // Live Activities sit beside the banner only when they too need
        // turning on.
        let showsActivities: Bool = !blocked || !model.activitiesEnabled
        let kinds: [ScoreAlertKind] = ScoreAlertKind.allCases
        let quietHours: Bool = preferences.preferences.quietHoursEnabled
        List {
            Section {
                // Off, asked or not: one banner, whose button turns them on
                // (S2). On: the status, and nothing to do.
                if let row = model.notificationsRow {
                    statusRow(row, identifier: "alerts.notifications")
                        .listCardRow(showsActivities ? .first : .only)
                } else {
                    ProgressView()
                        .frame(maxWidth: .infinity)
                        .listCardRow(showsActivities ? .first : .only)
                }
                if showsActivities {
                    statusRow(model.liveActivitiesRow, identifier: "alerts.liveActivities")
                        .listCardRow(.last)
                }
            }

            Section {
                ForEach(ordered) { team in
                    teamRow(team, status: statuses[team.id] ?? AlertsTeamRowStatus(kinds: nil, blocked: blocked))
                        .listCardRow(ListCardPosition.of(team, in: ordered))
                }
            } header: {
                ListGroupHeader("Game alerts")
            } footer: {
                ListFootnote(gameAlertsFooter(blocked: blocked, isMixed: isMixed))
            }

            Section {
                ForEach(Array(kinds.enumerated()), id: \.element) { index, kind in
                    kindToggle(kind)
                        // Dimmed while notifications are off, still
                        // editable: the choices are kept for then (S2).
                        .opacity(blocked ? 0.5 : 1)
                        .listCardRow(ListCardPosition.at(index, of: kinds.count))
                }
            } header: {
                ListGroupHeader("Alert types")
            } footer: {
                ListFootnote("Score updates include the end of each period. A team can choose its own types instead.")
            }

            Section {
                Toggle("Quiet Hours", isOn: preference(\.quietHoursEnabled))
                    .listCardRow(quietHours ? .first : .only)
                    .accessibilityHint("Delivers alerts silently, without a banner, during the hours below.")
                    .accessibilityIdentifier("alerts.quietHours")
                if quietHours {
                    DatePicker("From", selection: quietTime(\.quietStart), displayedComponents: .hourAndMinute)
                        .listCardRow(.middle)
                        .accessibilityIdentifier("alerts.quietHours.start")
                    DatePicker("To", selection: quietTime(\.quietEnd), displayedComponents: .hourAndMinute)
                        .listCardRow(.last)
                        .accessibilityIdentifier("alerts.quietHours.end")
                }
            } header: {
                ListGroupHeader("Quiet hours")
            } footer: {
                ListFootnote("Alerts still arrive in Notification Center during quiet hours, without a sound or a banner.")
            }
        }
        .themedList()
        .navigationTitle("Alerts")
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await model.refresh()
        }
        .task(id: store.teamIDs) {
            teams = await store.teamRefs()
        }
        .onChange(of: scenePhase) { _, phase in
            // Back from Settings, where either may have changed.
            guard phase == .active else { return }
            Task { await model.refresh() }
        }
    }

    // MARK: Pieces

    private func statusRow(_ row: AlertsStatusRow, identifier: String) -> some View {
        VStack(alignment: .leading, spacing: Theme.Grid.x1) {
            // The title in its own column beside the symbol, however
            // large the text (A2).
            HStack(alignment: .firstTextBaseline, spacing: Theme.Grid.x1) {
                // Hierarchical, and in the loss colour when off, so the
                // symbol carries the state as well as the title does (A-1).
                Image(systemName: row.systemImage)
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(row.tint == .off ? AnyShapeStyle(Theme.Outcome.loss) : AnyShapeStyle(Theme.Palette.link))
                    .accessibilityHidden(true)
                Text(row.title)
                    .foregroundStyle(Color.primary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .font(Theme.Typography.headline)
            Text(row.detail)
                .font(Theme.Typography.summary)
                .foregroundStyle(Theme.Palette.metadata)
            if let action = row.action, let title = row.actionTitle,
               let label = row.actionAccessibilityLabel {
                Button {
                    Task { await model.perform(action) }
                } label: {
                    // In the ink that reads on the theme's accent, which a
                    // pale accent's white label did not.
                    Text(title)
                        .font(Theme.Typography.action)
                        .foregroundStyle(Color(hexString: brandTheme.accentInkHex(scheme: colorScheme)))
                }
                // The screen's primary action, so prominent; a system
                // style, not glass, since it sits in a list row (A-2, B1).
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .tint(Color(hexString: brandTheme.accentHex(scheme: colorScheme)))
                .accessibilityLabel(label)
                .accessibilityHint(accessibilityHint(for: action))
                .accessibilityIdentifier("\(identifier).action")
            }
        }
        .padding(.vertical, Theme.Grid.half)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier(identifier)
    }

    /// Whether the system holds every alert back: notifications not allowed
    /// yet, or turned off. Unknown, and so not blocked, until the
    /// permission is read.
    private var alertsBlocked: Bool {
        model.notificationsBlocked
    }

    /// Under the teams: while notifications are off, that the choices
    /// wait for them; otherwise what the alerts are and when they're
    /// checked. Either way, that the teams sending alerts lead, when some
    /// don't.
    private func gameAlertsFooter(blocked: Bool, isMixed: Bool) -> String {
        let main = blocked
            ? "Your choices are saved and start working once notifications are on."
            : "Starts, scores, period ends and final scores for each team turned on. With the app closed, iOS decides when scores are checked, and may check rarely if you seldom open the app."
        return isMixed ? main + " Teams you get alerts for are shown first." : main
    }

    /// A team's row: its crest, its name over its league, and its alerts
    /// at a glance, pushing to their settings. While notifications are off
    /// a small bell-slash stands in for the choice, which is kept (S2).
    private func teamRow(_ team: TeamRef, status: AlertsTeamRowStatus) -> some View {
        NavigationLink {
            TeamAlertsView(team: team)
        } label: {
            HStack(spacing: Theme.Grid.x1) {
                TeamLogo(team: team, size: crestSize)
                    .frame(width: crestSize, height: crestSize)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: Theme.Grid.textPair) {
                    Text(team.displayName)
                        .font(Theme.Typography.body)
                        .foregroundStyle(Color.primary)
                    Text(team.league.badge)
                        .font(Theme.Typography.metadata)
                        .foregroundStyle(Theme.Palette.metadata)
                }
                Spacer(minLength: Theme.Grid.x1)
                if let text = status.text {
                    Text(text)
                        .font(Theme.Typography.body)
                        .foregroundStyle(Theme.Palette.metadata)
                } else {
                    Image(systemName: "bell.slash")
                        .font(Theme.Typography.row)
                        .foregroundStyle(Theme.Palette.metadata)
                        .accessibilityHidden(true)
                }
            }
        }
        .accessibilityLabel("Game alerts for \(team.displayName), \(team.league.badge): \(status.spoken)")
        .accessibilityHint("Shows this team's alert settings.")
        .accessibilityIdentifier("alerts.team.\(team.id)")
    }

    private func kindToggle(_ kind: ScoreAlertKind) -> some View {
        Toggle(kind.title, isOn: Binding(
            get: { preferences.preferences.sends(kind) },
            set: { sends in preferences.update { $0.setSends(sends, for: kind) } }
        ))
        .accessibilityHint("Turns \(kind.title.lowercased()) on or off for every team.")
        .accessibilityIdentifier("alerts.kind.\(kind.rawValue)")
    }

    /// A binding to one of the alert preferences, written through to the
    /// store.
    private func preference<Value>(_ keyPath: WritableKeyPath<AlertPreferences, Value> & Sendable) -> Binding<Value> {
        Binding(
            get: { preferences.preferences[keyPath: keyPath] },
            set: { value in preferences.update { $0[keyPath: keyPath] = value } }
        )
    }

    /// A time picker's binding to a quiet-hours bound, kept in minutes after
    /// midnight: shown as that time today, and read back as its hour and
    /// minute.
    private func quietTime(_ keyPath: WritableKeyPath<AlertPreferences, Int> & Sendable) -> Binding<Date> {
        let calendar = Calendar.current
        return Binding(
            get: {
                let minutes = AlertPreferences.normalized(preferences.preferences[keyPath: keyPath])
                return calendar.date(
                    bySettingHour: minutes / 60, minute: minutes % 60, second: 0, of: Date()
                ) ?? Date()
            },
            set: { date in
                let parts = calendar.dateComponents([.hour, .minute], from: date)
                let minutes = (parts.hour ?? 0) * 60 + (parts.minute ?? 0)
                preferences.update { $0[keyPath: keyPath] = minutes }
            }
        )
    }

    private func accessibilityHint(for action: AlertsSettingsAction) -> String {
        switch action {
        case .ask: "Shows the system prompt to allow notifications."
        case .openSettings: "Leaves myTeams for its page in the Settings app."
        }
    }
}

/// One followed team's game alerts (R-6): on or off, and either the global
/// alert types or the team's own (`FavoriteTeam.alertKinds`). Choosing a
/// type here stores the team's own set; going back to the global types
/// stores none, so the team follows later changes to them.
struct TeamAlertsView: View {
    let team: TeamRef

    private var store: FavoritesStore { .shared }
    private var preferences: AlertPreferencesStore { .shared }

    /// What a team's row says of its alerts (`AlertsTeamRowStatus`).
    static func status(_ kinds: AlertMask?) -> String {
        AlertsTeamRowStatus.choice(kinds)
    }

    private var kinds: AlertMask? { store.alertKinds(for: team.id) }

    var body: some View {
        let alertKinds: [ScoreAlertKind] = ScoreAlertKind.allCases
        List {
            Section {
                Toggle("Game Alerts", isOn: Binding(
                    get: { store.notify(for: team.id) },
                    set: { store.setNotify($0, for: team.id) }
                ))
                .listCardRow(.only)
                .accessibilityLabel("Game alerts for \(team.displayName), \(team.league.badge)")
                .accessibilityHint("Turns notifications for this team's games on or off.")
                .accessibilityIdentifier("alerts.toggle.\(team.id)")
            }

            if kinds != AlertMask() {
                Section {
                    Toggle("Use Default Types", isOn: Binding(
                        get: { kinds == nil },
                        set: { usesDefault in
                            store.setAlertKinds(usesDefault ? nil : ownKindsToStart, for: team.id)
                        }
                    ))
                    .listCardRow(.first)
                    .accessibilityHint("Follows the alert types chosen for every team.")
                    .accessibilityIdentifier("alerts.team.default")
                    ForEach(Array(alertKinds.enumerated()), id: \.element) { index, kind in
                        kindToggle(kind)
                            .listCardRow(ListCardPosition.at(index, of: alertKinds.count).joined(rowsBefore: true))
                    }
                } header: {
                    ListGroupHeader("Alert types")
                } footer: {
                    ListFootnote("Turn off Use Default Types to choose this team's own. Turning every type off turns its alerts off.")
                }
            }
        }
        .themedList()
        .navigationTitle(team.displayName)
        .navigationBarTitleDisplayMode(.inline)
    }

    /// The team's own kinds when it leaves the defaults: the global ones as
    /// they stand, or every kind should those all be off.
    private var ownKindsToStart: AlertMask {
        let global = preferences.preferences.kinds
        // The defaults send every kind.
        return global == AlertMask() ? AlertPreferences().kinds : global
    }

    private func kindToggle(_ kind: ScoreAlertKind) -> some View {
        Toggle(kind.title, isOn: Binding(
            get: {
                guard let kinds else { return preferences.preferences.sends(kind) }
                return kinds.contains(kind.mask)
            },
            set: { sends in
                var own = kinds ?? ownKindsToStart
                if sends {
                    own.insert(kind.mask)
                } else {
                    own.remove(kind.mask)
                }
                store.setAlertKinds(own, for: team.id)
            }
        ))
        .disabled(kinds == nil)
        .accessibilityHint("Turns \(kind.title.lowercased()) on or off for this team.")
        .accessibilityIdentifier("alerts.team.kind.\(kind.rawValue)")
    }
}

#Preview {
    NavigationStack {
        AlertsSettingsView()
    }
}
