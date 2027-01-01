//
//  SettingsView.swift
//  myTeams
//
//  Created by Stephen Rector on 10/4/26.
//  Copyright © 2026 Stephen Rector. All rights reserved.
//

import SwiftUI

/// The reader's choice of light or dark, or the system's. Stored in
/// `UserDefaults` under `storageKey` and applied to the whole app at the
/// root (`MyTeamsApp`).
enum AppAppearance: String, CaseIterable, Identifiable, Sendable {
    case system
    case light
    case dark

    /// The `UserDefaults` key the choice is stored under.
    static let storageKey = "settings.appearance"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .system: "System"
        case .light: "Light"
        case .dark: "Dark"
        }
    }

    /// The scheme to force, or `nil` to follow the system.
    var colorScheme: ColorScheme? {
        switch self {
        case .system: nil
        case .light: .light
        case .dark: .dark
        }
    }
}

/// What the About section says about this build.
enum AboutInfo {
    /// "2.0.0 (1)": the marketing version and the build number from an
    /// Info.plist, or a dash for whichever is missing.
    static func versionText(info: [String: Any]?) -> String {
        let version = info?["CFBundleShortVersionString"] as? String ?? "–"
        let build = info?["CFBundleVersion"] as? String ?? "–"
        return "\(version) (\(build))"
    }
}

/// The app's settings: the reader's teams and their game alerts, the
/// display (appearance, the theme, `ThemeSettingsView`, and Home's
/// sections), the advanced settings, and photo credits and what build this
/// is.
///
/// Every row leads with a symbol in one column, so the titles line up and
/// wrap beside it at any text size (`SettingsRowLabelStyle`, S1, A2). The
/// list sits on the brand theme's field, each group's rows in one card
/// (`View.themedList()`, `View.listCardRow(_:)`).
///
/// Opened from the gear in Home's or a team page's navigation bar, as a
/// sheet with its own stack. `Home` presents it, not the page: removing
/// the page's team in Edit My Teams unmounts the page, and Settings stays
/// up (A-5).
struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.scenePhase) private var scenePhase

    @AppStorage(AppAppearance.storageKey) private var appearance: AppAppearance = .system
    /// The brand theme, named on the Theme row and tinting the sheets
    /// opened from here (O3).
    @AppStorage(BrandTheme.storageKey) private var theme: BrandTheme = .classic

    @State private var showsBrowser = false

    /// The team picker opened to add teams: the tab bar holds teams only,
    /// so this is the way to follow another (t_fa6748f4).
    @State private var showsAddTeams = false

    /// Whether the alerts screen is pushed. Its row is a button, not a
    /// link, so that Turn On beside it keeps its own taps.
    @State private var showsAlerts = false

    /// The notification permission, for the Alerts row's On or Off.
    @State private var alerts = AlertsSettingsModel.live()

    private var store: FavoritesStore { .shared }

    /// "On" or "Off" for the Alerts row (`AlertsSummary`); `nil` until the
    /// permission is read.
    private var alertsValue: String? {
        AlertsSummary.value(
            permission: alerts.permission,
            anyTeamOn: store.teamIDs.contains { AlertsTeamRowStatus(kinds: store.alertKinds(for: $0), blocked: false).isOn }
        )
    }

    var body: some View {
        NavigationStack {
            Form {
                teamsSection
                displaySection
                moreSection
                aboutSection
            }
            .labelStyle(SettingsRowLabelStyle())
            .themedList()
            .onAppear {
                FavoritesStore.shared.publishToWidgets()
                // Again on each return from Alerts, where it may change.
                Task { await alerts.refresh() }
            }
            .onChange(of: scenePhase) { _, phase in
                // Back from the Settings app, where Turn On may have led.
                guard phase == .active else { return }
                Task { await alerts.refresh() }
            }
            .navigationDestination(isPresented: $showsAlerts) {
                AlertsSettingsView()
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    // Every change applies at once: nothing to confirm, so
                    // it closes, as the system's glass xmark where a sheet's
                    // close goes (B-9, X-8).
                    Button(role: .close) {
                        dismiss()
                    } label: {
                        Label("Close", systemImage: "xmark")
                    }
                    // The toolbar's own icon-only label, not a row's.
                    .labelStyle(.iconOnly)
                    .accessibilityIdentifier("settings.done")
                }
            }
        }
        // The theme's accent on every control, here and in the sheets
        // opened from here, never the system's blue (O3).
        .tint(theme.swatchColor)
        .sheet(isPresented: $showsBrowser) {
            TeamBrowserView()
                .tint(theme.swatchColor)
        }
        .sheet(isPresented: $showsAddTeams) {
            TeamBrowserView(title: "Add Teams")
                .tint(theme.swatchColor)
        }
    }

    // MARK: Sections

    /// The reader's teams first: what the app is for.
    private var teamsSection: some View {
        Section {
            Button {
                showsAddTeams = true
            } label: {
                sheetRow("Add Teams", systemImage: "plus.circle")
            }
            .listCardRow(.first)
            .accessibilityHint("Find a team by sport, league or name, and follow it.")
            .accessibilityIdentifier("settings.addTeams")

            Button {
                showsBrowser = true
            } label: {
                sheetRow("Edit My Teams", systemImage: "list.star")
            }
            .listCardRow(.middle)
            .accessibilityHint("Add, remove or reorder the teams you follow.")
            .accessibilityIdentifier("settings.teams")

            alertsRow
                .listCardRow(.last)
        } header: {
            ListGroupHeader("Teams")
        }
    }

    private var displaySection: some View {
        Section {
            Picker(selection: $appearance) {
                ForEach(AppAppearance.allCases) { option in
                    Text(option.title).tag(option)
                }
            } label: {
                Label("Appearance", systemImage: "circle.lefthalf.filled")
            }
            // The chosen value reads as a link does.
            .tint(Theme.Palette.linkColor(accent: theme.linkAccent))
            .listCardRow(.first)
            .accessibilityHint("Choose light, dark, or the system's appearance.")
            .accessibilityIdentifier("settings.appearance")

            // The brand theme, on its own screen: the palette grid is
            // too tall for this list.
            NavigationLink {
                ThemeSettingsView()
            } label: {
                LabeledContent {
                    Text(theme.title)
                        .foregroundStyle(Theme.Palette.metadata)
                } label: {
                    Label("Theme", systemImage: "paintpalette")
                }
            }
            .listCardRow(.middle)
            .accessibilityLabel("Theme")
            .accessibilityValue(theme.title)
            .accessibilityHint("Choose the palette for the accent color, the myTeams logo and the app icon.")
            .accessibilityIdentifier("settings.theme")

            // Customize Home, as Home's foot opens it: its sections,
            // and what Around Your Leagues shows.
            NavigationLink {
                HomeCustomizeSheet(isPushed: true)
            } label: {
                Label("Home", systemImage: "house")
            }
            .listCardRow(.last)
            .accessibilityHint("Show, hide and reorder Home's sections, and choose the league games it shows.")
            .accessibilityIdentifier("settings.home")
        } header: {
            ListGroupHeader("Display")
        }
    }

    /// The API-Football key and the widget diagnostics: for the few who
    /// need them, a screen of their own rather than the middle of
    /// everyone's Settings.
    private var moreSection: some View {
        Section {
            NavigationLink {
                AdvancedSettingsView()
            } label: {
                Label("Advanced", systemImage: "wrench.and.screwdriver")
            }
            .listCardRow(.only)
            .accessibilityHint("Your own API-Football key for soccer photos, and widget sharing details.")
            .accessibilityIdentifier("settings.advanced")
        } header: {
            ListGroupHeader("More")
        }
    }

    private var aboutSection: some View {
        Section {
            // Where a player photo came from Wikimedia Commons, its
            // author and licence (`AthleteHeadshot`).
            NavigationLink {
                PhotoCreditsView()
            } label: {
                Label("Photo Credits", systemImage: "photo.on.rectangle")
            }
            .listCardRow(.first)
            .accessibilityHint("Lists the Wikimedia Commons player photos shown, with their authors and licences.")
            .accessibilityIdentifier("settings.photoCredits")

            // Whose names, crests and data these are, and what the app
            // does with the reader's own (`LegalView`).
            NavigationLink {
                LegalView()
            } label: {
                Label("Legal & Privacy", systemImage: "doc.text")
            }
            .listCardRow(.middle)
            .accessibilityHint("Trademark notices, where the data comes from, and the privacy policy.")
            .accessibilityIdentifier("settings.legal")

            LabeledContent {
                Text(AboutInfo.versionText(info: Bundle.main.infoDictionary))
                    .foregroundStyle(Theme.Palette.metadata)
            } label: {
                Label("Version", systemImage: "info.circle")
            }
            .listCardRow(.last)
            .accessibilityIdentifier("settings.version")
        } header: {
            ListGroupHeader("About")
        } footer: {
            logo
        }
    }

    // MARK: Rows

    /// The alerts screen's row: the permission, Live Activities and each
    /// team's alerts. A plain bell, and whether they're on (S1). While
    /// the system holds every alert back the row says so under its title,
    /// and offers to turn notifications on from here.
    private var alertsRow: some View {
        let note: String? = AlertsSummary.note(permission: alerts.permission)
        let turnOn: AlertsSettingsAction? = AlertsSummary.turnOnAction(permission: alerts.permission)
        let value: String = note ?? alertsValue ?? ""
        return HStack(spacing: Theme.Grid.x1) {
            // Plain and borderless, so the list leaves each button its own
            // taps rather than making the whole row one.
            Button {
                showsAlerts = true
            } label: {
                HStack(spacing: Theme.Grid.x1) {
                    Label {
                        VStack(alignment: .leading, spacing: Theme.Grid.textPair) {
                            Text("Alerts")
                            if let note {
                                // The words say it; the colour only echoes them.
                                Text(note)
                                    .font(Theme.Typography.metadata)
                                    .foregroundStyle(Theme.Outcome.loss)
                            }
                        }
                    } icon: {
                        Image(systemName: "bell")
                    }
                    Spacer(minLength: Theme.Grid.x1)
                    if turnOn == nil {
                        Text(alertsValue ?? "")
                            .foregroundStyle(Theme.Palette.metadata)
                        rowChevron
                    }
                }
                .frame(maxWidth: .infinity, minHeight: Theme.Layout.minimumHitTarget, alignment: .leading)
                .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Alerts")
            .accessibilityValue(value)
            .accessibilityHint("Choose which teams send game alerts, and allow notifications.")
            .accessibilityIdentifier("settings.alerts")

            if let turnOn {
                Button {
                    Task { await alerts.perform(turnOn) }
                } label: {
                    Text(AlertsSummary.turnOnTitle)
                        .font(Theme.Typography.headerLink)
                        .foregroundStyle(Theme.Palette.link)
                        .frame(minHeight: Theme.Layout.minimumHitTarget)
                        .contentShape(.rect)
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(AlertsStatusRow.turnOnNotificationsTitle)
                .accessibilityHint(turnOn == .ask
                    ? "Shows the system prompt to allow notifications."
                    : "Leaves myTeams for its page in the Settings app.")
                .accessibilityIdentifier("settings.alerts.turnOn")
            }
        }
    }

    /// A row that opens a sheet: its symbol and title in the primary
    /// colour, not the tint a button's label takes, and a chevron, as the
    /// rows that push have.
    private func sheetRow(_ title: String, systemImage: String) -> some View {
        HStack {
            Label(title, systemImage: systemImage)
            Spacer(minLength: Theme.Grid.x1)
            rowChevron
        }
        .contentShape(Rectangle())
    }

    /// The chevron of a row that is a button, drawn as a link's is.
    private var rowChevron: some View {
        Image(systemName: "chevron.forward")
            .font(Theme.Typography.metadata.weight(.semibold))
            .foregroundStyle(Theme.Palette.metadata)
            .accessibilityHidden(true)
    }

    /// The brand logo, in the art drawn for the scheme on screen: the
    /// shipped wordmark art for the classic theme, the theme's otherwise.
    private var logo: some View {
        BrandLogoMark(art: colorScheme == .dark ? "myTeamsLogoOnDark" : "myTeamsLogoOnLight")
            .frame(width: BrandLogo.footer)
            .frame(maxWidth: .infinity)
            .padding(.top, Theme.Grid.x3)
            .accessibilityLabel("myTeams")
    }
}

/// A settings row's label at any text size: the symbol in a column of its
/// own, in the link colour, and the title in the primary colour beside it,
/// first baselines aligned. A long title, or a large text size, wraps
/// within its column rather than under the symbol (A2), and the row's
/// separator starts where the title does.
struct SettingsRowLabelStyle: LabelStyle {
    func makeBody(configuration: Configuration) -> some View {
        SettingsRowLabel(configuration: configuration)
    }
}

private struct SettingsRowLabel: View {
    let configuration: LabelStyleConfiguration

    /// The symbol column, which grows with the text beside it.
    @ScaledMetric(relativeTo: .body) private var iconWidth: CGFloat = Theme.Grid.x4

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Grid.x1) {
            configuration.icon
                .foregroundStyle(Theme.Palette.link)
                .frame(width: iconWidth)
                .accessibilityHidden(true)
            configuration.title
                .foregroundStyle(Color.primary)
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .alignmentGuide(.listRowSeparatorLeading) { dimensions in
                    dimensions[.leading]
                }
        }
    }
}

/// Settings few people need: where soccer photos ESPN lacks may come from
/// (TheSportsDB, on by default; FotMob, an experiment, off), the reader's
/// own API-Football key for more of them, and what the app was signed with
/// and where it shares the favorites, to compare with the widget's face on
/// a re-signed install (`SharedStoreDiagnostics`).
struct AdvancedSettingsView: View {
    /// The app's sharing diagnostics, read as the screen opens, after
    /// Settings published the favorites.
    @State private var sharing: SharedStoreDiagnostics?

    /// Soccer Photos: stored where `AthleteHeadshot` reads them, so a change
    /// applies to the next headshot drawn (`SoccerPhotoSettings`).
    @AppStorage(SoccerPhotoSettings.theSportsDBKey) private var theSportsDBEnabled = SoccerPhotoSettings.theSportsDBDefault
    @AppStorage(SoccerPhotoSettings.fotMobKey) private var fotMobEnabled = SoccerPhotoSettings.fotMobDefault

    var body: some View {
        let lines: [String] = sharing?.lines ?? []
        Form {
            Section {
                Toggle("TheSportsDB", isOn: $theSportsDBEnabled)
                    .listCardRow(.first)
                    .accessibilityHint("Looks up soccer player photos ESPN doesn't have in TheSportsDB.")
                    .accessibilityIdentifier("settings.thesportsdb.enabled")

                Toggle("FotMob (Experimental)", isOn: $fotMobEnabled)
                    .listCardRow(.last)
                    .accessibilityHint("Looks up soccer player photos ESPN doesn't have through FotMob's unofficial endpoints.")
                    .accessibilityIdentifier("settings.fotmob.enabled")
            } header: {
                ListGroupHeader("Soccer photos")
                    .accessibilityIdentifier("settings.soccerPhotos")
            } footer: {
                ListFootnote("Where ESPN has no photo of a soccer player, the app can look for one elsewhere. TheSportsDB is a free, community-run sports database, asked a few players at a time. FotMob (Experimental) uses FotMob's unofficial public endpoints, which may stop working at any time. Photos belong to their owners.")
            }

            ApiFootballSettingsSection()

            Section {
                ForEach(Array(lines.enumerated()), id: \.element) { index, line in
                    Text(line)
                        .font(Theme.Typography.metadata.monospaced())
                        .textSelection(.enabled)
                        .listCardRow(ListCardPosition.at(index, of: lines.count))
                }
            } header: {
                ListGroupHeader("Widget sharing")
            }
            .accessibilityIdentifier("settings.widgetSharing")
        }
        .themedList()
        .onAppear {
            sharing = SharedStoreDiagnostics.current()
        }
        .navigationTitle("Advanced")
        .navigationBarTitleDisplayMode(.inline)
    }
}

// MARK: - List cards

/// Where a row sits in its section of an inset-grouped list, which
/// decides the corners of the section's card it rounds
/// (`View.listCardRow(_:)`).
enum ListCardPosition: Equatable, Sendable {
    /// The section's one row.
    case only
    /// The first of several rows.
    case first
    /// A row with others above and below it.
    case middle
    /// The last of several rows.
    case last

    /// The position that rounds the card's top, its foot, both or neither.
    init(roundsTop: Bool, roundsBottom: Bool) {
        switch (roundsTop, roundsBottom) {
        case (true, true): self = .only
        case (true, false): self = .first
        case (false, true): self = .last
        case (false, false): self = .middle
        }
    }

    /// Whether the row is the top of its card.
    var roundsTop: Bool { self == .only || self == .first }
    /// Whether the row is the foot of its card.
    var roundsBottom: Bool { self == .only || self == .last }

    /// The position of the row at `index` of a section's `count` rows.
    static func at(_ index: Int, of count: Int) -> ListCardPosition {
        ListCardPosition(roundsTop: index <= 0, roundsBottom: index >= count - 1)
    }

    /// The position of `item` among a section's `items`, by id.
    static func of<Item: Identifiable>(_ item: Item, in items: [Item]) -> ListCardPosition {
        ListCardPosition(
            roundsTop: items.first?.id == item.id,
            roundsBottom: items.last?.id == item.id
        )
    }

    /// The position once the section holds other rows before these, after
    /// them, or both: a run of rows that follows a fixed one no longer
    /// rounds the card's top.
    func joined(rowsBefore: Bool = false, rowsAfter: Bool = false) -> ListCardPosition {
        ListCardPosition(roundsTop: roundsTop && !rowsBefore, roundsBottom: roundsBottom && !rowsAfter)
    }
}

/// A list row's share of its section's card: the card's surface, with the
/// card's corners where the row is its top or its foot.
struct ListCardBackground: View {
    let position: ListCardPosition

    var body: some View {
        if position == .only {
            // A rounded rectangle keeps its corners to half a short row's
            // height.
            Theme.Radius.cardShape
                .fill(Theme.Surface.contentCard)
        } else {
            let top: CGFloat = position.roundsTop ? Theme.Radius.card : 0
            let bottom: CGFloat = position.roundsBottom ? Theme.Radius.card : 0
            UnevenRoundedRectangle(
                topLeadingRadius: top,
                bottomLeadingRadius: bottom,
                bottomTrailingRadius: bottom,
                topTrailingRadius: top,
                style: .continuous
            )
            .fill(Theme.Surface.contentCard)
        }
    }
}

extension View {
    /// Draws a row of a `List` or `Form` as part of its section's card: an
    /// opaque content card with the app's card corners, the same card a
    /// section of Home sits in, rather than the list's own shape. Say
    /// where the row sits in its section.
    func listCardRow(_ position: ListCardPosition) -> some View {
        listRowBackground(ListCardBackground(position: position))
    }

    /// A `List` or `Form` of cards on the brand theme's field, as the
    /// screens with no hero are (Search, Settings): the list's own
    /// background gives way to `themeAmbientPage()`.
    func themedList() -> some View {
        scrollContentBackground(.hidden)
            .themeAmbientPage()
    }
}

/// A section's title in a list, on the page above its card as a page's
/// section titles are (`PageSectionHeader`), with at most one accessory.
/// Its leading edge is the card's.
struct ListPageHeader<Accessory: View>: View {
    private let title: String
    private let accessory: Accessory

    init(_ title: String, @ViewBuilder accessory: () -> Accessory) {
        self.title = title
        self.accessory = accessory()
    }

    var body: some View {
        PageSectionHeader(title) {
            accessory
        }
        .textCase(nil)
        .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: Theme.Layout.headerToContent, trailing: 0))
    }
}

extension ListPageHeader where Accessory == EmptyView {
    init(_ title: String) {
        self.init(title) { EmptyView() }
    }
}

/// A group's label over its card in a list: sentence case, in primary
/// ink, which reads on the theme's field where the list's own grey does
/// not.
struct ListGroupHeader: View {
    private let title: String

    init(_ title: String) {
        self.title = title
    }

    var body: some View {
        Text(title)
            .font(Theme.Typography.groupLabel)
            .foregroundStyle(Color.primary)
            .textCase(nil)
    }
}

/// The note under a list's card: what its rows do, or a count.
struct ListFootnote: View {
    private let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .font(Theme.Typography.metadata)
            .foregroundStyle(Theme.Palette.metadata)
    }
}

#Preview {
    SettingsView()
}

// MARK: - Legal & Privacy

/// The words of the Legal & Privacy screen (`LegalView`), which the
/// site's privacy page repeats (`site/privacy.html`): kept here as plain
/// text so the two can be checked against each other.
enum LegalText {
    /// One titled block of paragraphs.
    struct Block: Identifiable, Hashable, Sendable {
        let title: String
        let paragraphs: [String]

        var id: String { title }
    }

    static let trademarks = Block(title: "Trademarks", paragraphs: [
        "myTeams is an independent app. It is not affiliated with, endorsed by or sponsored by ESPN, or by any league, conference, team, school or player.",
        "Team, school and league names, logos, crests and colors are trademarks of their owners. They appear here only to identify the teams and games you follow.",
    ])

    static let sources = Block(title: "Where the data comes from", paragraphs: [
        "Scores, schedules, standings, statistics, rankings, headlines and most photos come from ESPN's publicly available feeds, and belong to ESPN and its licensors. A headline opens the original story.",
        "Where ESPN has no photo of a player, one may come from Wikimedia Commons, TheSportsDB, or, only if you turn them on, API-Football or FotMob. Photo Credits lists what has been shown and its licences.",
    ])

    static let privacy = Block(title: "Privacy", paragraphs: [
        "myTeams has no accounts, no ads, no analytics and no tracking. Its developer collects nothing about you and receives nothing from the app.",
        "Your teams and settings are kept on your device. With iCloud on, they sync through your own iCloud account, so your devices match; the developer cannot see them.",
        "To show your teams, the app asks ESPN's servers for the teams and leagues you look at, and loads images from them. As with any website, those servers see your device's IP address. When it looks for a missing player photo, it sends only the player's or club's name or id to the services above.",
        "An API-Football key you enter is kept in your device's Keychain and sent only to API-Football.",
        "Calendar access is used only to add the games you choose, and to move a game the app added when it is rescheduled. Score alerts are made on your device; nothing is sent to a notification server.",
        "Deleting the app removes what it stored on your device. Synced settings can be removed in iCloud settings, under Manage Storage.",
    ])

    static let all = [trademarks, sources, privacy]

    /// When the privacy text last changed.
    static let privacyUpdated = "January 2027"
}

/// Settings → About → Legal & Privacy: the trademark notice, where the
/// data comes from, and the privacy policy, each a card of plain
/// paragraphs (`LegalText`).
struct LegalView: View {
    var body: some View {
        List {
            ForEach(LegalText.all) { block in
                Section {
                    VStack(alignment: .leading, spacing: Theme.Grid.x1) {
                        ForEach(block.paragraphs, id: \.self) { paragraph in
                            Text(paragraph)
                                .font(Theme.Typography.body)
                                .foregroundStyle(Color.primary)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    .padding(.vertical, Theme.Grid.half)
                    .listCardRow(.only)
                    .accessibilityElement(children: .combine)
                    .accessibilityIdentifier("legal.\(block.title)")
                } header: {
                    ListGroupHeader(block.title)
                } footer: {
                    if block == LegalText.privacy {
                        ListFootnote("Privacy policy last updated \(LegalText.privacyUpdated).")
                    }
                }
            }
        }
        // Settings' cards on the brand theme's field.
        .themedList()
        .navigationTitle("Legal & Privacy")
        .navigationBarTitleDisplayMode(.inline)
    }
}

