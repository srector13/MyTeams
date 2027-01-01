//
//  ThemeSettingsView.swift
//  myTeams
//
//  Created by Stephen Rector on 10/10/26.
//  Copyright © 2026 Stephen Rector. All rights reserved.
//

import ImageIO
import SwiftUI
import UIKit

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
///
/// Under the themes, an icon in each followed team's colours
/// (`TeamIconPicker`): the app icon alone, the accent staying the theme's.
/// Picking a theme puts the icon back to the theme's.
struct ThemeSettingsView: View {
    @AppStorage(BrandTheme.storageKey) private var theme: BrandTheme = .classic
    /// The followed team whose icon is on, and that icon (`TeamIcon`);
    /// both empty for the theme's icon.
    @AppStorage(TeamIcon.teamKey) private var teamIconTeamID = ""
    @AppStorage(TeamIcon.nameKey) private var teamIconName = ""
    /// Whether iOS refused the last icon change.
    @State private var iconFailed = false

    /// The icon iOS should show for what is picked here.
    private var wantedIconName: String? {
        AppIconSwitcher.wantedIconName(theme: theme, teamIconName: teamIconName)
    }

    /// Back to the theme's icon.
    private func clearTeamIcon() {
        teamIconTeamID = ""
        teamIconName = ""
    }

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

                    ThemePicker(selection: $theme, identifierPrefix: "settings.theme", onRefusal: clearTeamIcon)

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

                    TeamIconPicker(teamID: $teamIconTeamID, iconName: $teamIconName) {
                        // A refused icon: the default theme and its icon.
                        theme = .classic
                    }
                    .padding(.top, Theme.Grid.x2)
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
        // A theme picked: its own icon again, whatever team's was on.
        .onChange(of: theme) { _, _ in
            clearTeamIcon()
        }
        .onAppear {
            // Shown again if the icon couldn't follow the pick last time.
            iconFailed = wantedIconName != nil && !AppIconSwitcher.shows(wantedIconName)
        }
        .onDisappear {
            let name = wantedIconName
            Task {
                await AppIconSwitcher.apply(iconName: name)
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
    /// A refused theme was tapped (`BrandTheme.isRefused`): called once
    /// the selection has gone back to classic, for whatever else the
    /// caller puts back with it.
    var onRefusal: @MainActor () -> Void = {}

    /// The refusal on show (`MagicWordView`).
    @State private var refusal: MagicWord?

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
        .magicWord($refusal)
    }

    /// A tap on `theme`'s tile: it's picked, unless it's refused, when
    /// nothing is picked and the default comes back.
    private func pick(_ theme: BrandTheme) {
        guard theme.isRefused else {
            selection = theme
            return
        }
        selection = .classic
        onRefusal()
        refusal = MagicWord()
    }

    private func tile(_ theme: BrandTheme) -> some View {
        let selected = theme == selection
        return Button {
            pick(theme)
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

// MARK: - Team icons

/// An app icon in each followed team's colours (`TeamIcon`), as tiles
/// under the themes: a tap picks the team's icon, a second tap goes back
/// to the theme's. Only the icon changes; the accent stays the theme's.
/// Nothing is drawn until the favorites resolve, or with none followed.
///
/// An icon on a purple field is refused, as the purple theme is
/// (`TeamIcon.isRefused`).
struct TeamIconPicker: View {
    /// The team whose icon is on, by id; empty for none.
    @Binding var teamID: String
    /// That icon's name; empty for none.
    @Binding var iconName: String
    /// A refused icon was tapped, and no team's icon is on any more: the
    /// caller puts the theme back to the default.
    let onRefusal: @MainActor () -> Void

    @State private var teams: [TeamRef] = []
    @State private var refusal: MagicWord?

    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    private let store = FavoritesStore.shared

    /// The art's side on a tile.
    private let artSize = Theme.Grid.x8

    static let note = "Your teams' colors as the app icon. The accent stays with the theme, and a second tap goes back to the theme's icon."

    private var columns: [GridItem] {
        dynamicTypeSize.isAccessibilitySize
            ? [GridItem(.flexible(), spacing: Theme.Layout.cardGap)]
            : [GridItem(.adaptive(minimum: 128, maximum: 200), spacing: Theme.Layout.cardGap)]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Layout.headerToContent) {
            if !teams.isEmpty {
                Text("Team icons")
                    .font(Theme.Typography.groupLabel)
                    .foregroundStyle(Color.primary)
                    .frame(minHeight: Theme.Layout.headerHeight, alignment: .leading)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("settings.teamIcons")

                LazyVGrid(columns: columns, spacing: Theme.Layout.cardGap) {
                    ForEach(teams) { team in
                        tile(team)
                    }
                }

                Text(Self.note)
                    .font(Theme.Typography.metadata)
                    .foregroundStyle(Theme.Palette.metadata)
                    .padding(.top, Theme.Grid.x1)
            }
        }
        .task(id: store.resolutionKey) {
            teams = await store.teamRefs()
        }
        .magicWord($refusal)
    }

    /// A tap on a team's tile: its icon goes on, or off again if it was
    /// on. A refused icon goes on for no one.
    private func pick(_ team: TeamRef, look: TeamIcon.Look) {
        if TeamIcon.isRefused(look) {
            teamID = ""
            iconName = ""
            onRefusal()
            refusal = MagicWord()
        } else if teamID == team.id {
            teamID = ""
            iconName = ""
        } else {
            teamID = team.id
            iconName = look.iconName
        }
    }

    @ViewBuilder
    private func tile(_ team: TeamRef) -> some View {
        if let look = TeamIcon.look(for: team) {
            let selected = teamID == team.id
            let accent = TeamColors.accent(for: team)
            Button {
                pick(team, look: look)
            } label: {
                VStack(alignment: .leading, spacing: Theme.Grid.x1) {
                    TeamIconArt(look: look)
                        .frame(width: artSize, height: artSize)
                        .frame(maxWidth: .infinity)
                        .padding(Theme.Grid.x1)
                        .background(Color(uiColor: .tertiarySystemFill), in: Theme.Radius.smallShape)

                    HStack(spacing: Theme.Grid.x1) {
                        TeamLogo(team: team, size: Theme.Layout.Crest.m)
                            .withoutTeamLinks()
                        Spacer(minLength: 0)
                        if selected {
                            Image(systemName: "checkmark.circle.fill")
                                .font(Theme.Typography.action)
                                .symbolRenderingMode(.palette)
                                .foregroundStyle(.white, accent)
                                .dynamicTypeSize(...DynamicTypeSize.xLarge)
                        }
                    }

                    Text(TeamTags.name(team.shortName, tag: TeamTags.tags(for: teams)[team.id]))
                        .font(Theme.Typography.rowEmphasized)
                        .foregroundStyle(Color.primary)
                        .lineLimit(dynamicTypeSize.isAccessibilitySize ? 2 : 1)
                }
                .padding(Theme.Grid.x1)
                .background(Theme.Surface.contentCard, in: Theme.Radius.innerShape)
                .overlay {
                    Theme.Radius.innerShape
                        .strokeBorder(selected ? accent : Color.clear, lineWidth: 2)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(team.displayName) icon")
            .accessibilityAddTraits(.isButton)
            .accessibilityAddTraits(selected ? .isSelected : [])
            .accessibilityIdentifier("settings.teamIcon.\(team.id)")
        }
    }
}

/// A team icon's art, drawn as `scripts/app-icon/generate.js` renders the
/// icon the app ships: the field lit from above, the lanes as glass where
/// they are ink and solid where they are a second team colour, and the
/// tee in whichever ink reads on the field. On the designer's 1024 grid,
/// scaled to the frame.
struct TeamIconArt: View {
    let look: TeamIcon.Look

    /// The lanes' arches, by the radius of each one's centre line,
    /// outermost first.
    private static let radii: [CGFloat] = [157, 103, 49]
    private static let stroke: CGFloat = 34
    /// The tee's stems, by their left edges.
    private static let stems: [CGFloat] = [441, 495, 549]

    /// The field's colours from its top to its foot.
    private var fieldStops: [String] {
        let field = look.field
        let lightness = TeamIcon.oklab(field)?.l ?? 0.5
        if lightness > 0.82 {
            return [TeamColors.shiftingLightness(field, by: -0.01), field, TeamColors.shiftingLightness(field, by: -0.10)]
        }
        if lightness < 0.18 {
            return [TeamColors.shiftingLightness(field, by: 0.10), TeamColors.shiftingLightness(field, by: 0.13), field]
        }
        return [
            TeamColors.shiftingLightness(field, by: 0.055),
            TeamColors.shiftingLightness(field, by: 0.075),
            TeamColors.shiftingLightness(field, by: -0.13),
        ]
    }

    /// Each lane's colour, outermost first.
    private var laneColors: [Color] {
        if look.lanesAreInk {
            return [0.40, 0.58, 0.80].map { Color(hexString: look.lanes).opacity($0) }
        }
        return [-0.07, -0.035, 0].map { Color(hexString: TeamColors.shiftingLightness(look.lanes, by: $0)) }
    }

    private var teeColor: Color {
        let onWhite = TeamColors.contrastRatio(look.field, TeamIcon.lightInk) ?? 21
        return Color(hexString: onWhite >= 2.2 ? TeamIcon.lightInk : TeamIcon.darkInk)
    }

    var body: some View {
        let stops = fieldStops.map { Color(hexString: $0) }
        let lanes = laneColors
        let tee = teeColor
        let radii = Self.radii
        let stems = Self.stems
        let stroke = Self.stroke
        Canvas { context, size in
            let unit = min(size.width, size.height) / 1024
            context.scaleBy(x: unit, y: unit)
            // The Home Screen's corner, near enough: 22% of the side.
            context.clip(to: Path(
                roundedRect: CGRect(x: 0, y: 0, width: 1024, height: 1024),
                cornerRadius: 229,
                style: .continuous
            ))

            context.fill(
                Path(CGRect(x: 0, y: 0, width: 1024, height: 1024)),
                with: .linearGradient(
                    Gradient(stops: [
                        Gradient.Stop(color: stops[0], location: 0),
                        Gradient.Stop(color: stops[1], location: 0.32),
                        Gradient.Stop(color: stops[2], location: 1),
                    ]),
                    startPoint: CGPoint(x: 0, y: 0),
                    endPoint: CGPoint(x: 0, y: 1024)
                )
            )

            let style = StrokeStyle(lineWidth: stroke, lineCap: .butt)
            for (index, radius) in radii.enumerated() {
                var left = Path()
                left.move(to: CGPoint(x: 328 - radius, y: 751))
                left.addLine(to: CGPoint(x: 328 - radius, y: 446))
                left.addArc(
                    center: CGPoint(x: 328, y: 446), radius: radius,
                    startAngle: .degrees(180), endAngle: .degrees(270), clockwise: false
                )
                var right = Path()
                right.move(to: CGPoint(x: 696, y: 446 - radius))
                right.addArc(
                    center: CGPoint(x: 696, y: 446), radius: radius,
                    startAngle: .degrees(270), endAngle: .degrees(360), clockwise: false
                )
                right.addLine(to: CGPoint(x: 696 + radius, y: 751))
                context.stroke(left, with: .color(lanes[index]), style: style)
                context.stroke(right, with: .color(lanes[index]), style: style)

                // The tee's bar between the two arches.
                let bar = CGRect(x: 328, y: 446 - radius - stroke / 2, width: 368, height: stroke)
                context.fill(Path(bar), with: .color(tee))
            }
            for stem in stems {
                context.fill(Path(CGRect(x: stem, y: 380, width: stroke, height: 371)), with: .color(tee))
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}

// MARK: - The magic word

/// One refusal on show: a value, so each tap presents afresh.
struct MagicWord: Identifiable {
    let id = UUID()
}

extension View {
    /// Presents the refusal (`MagicWordView`) over everything while
    /// `refusal` is set.
    func magicWord(_ refusal: Binding<MagicWord?>) -> some View {
        fullScreenCover(item: refusal) { _ in
            MagicWordView()
        }
    }
}

/// What picking purple gets: the wagging finger from Jurassic Park's
/// locked-out terminal, "Ah ah ah! You didn't say the magic word!", for a
/// few seconds or until a tap.
///
/// The clip is film footage, so it isn't in the app: it plays from where
/// it's hosted, and a drawn finger wags in its place until it arrives,
/// when it can't be fetched, and under Reduce Motion.
struct MagicWordView: View {
    @Environment(\.dismiss) private var dismiss

    /// The clip, once fetched.
    @State private var clip: UIImage?
    /// The drawn finger's swing.
    @State private var wags = false

    private var settings = AdaptiveSettings()

    /// Where the clip is hosted, tried in order.
    static let sources: [URL] = [
        "https://media1.tenor.com/m/L8AYpRPThEwAAAAC/ned-jurassic-park.gif",
        "https://media.giphy.com/media/wSSooF0fJM97W/giphy.gif",
    ].compactMap { URL(string: $0) }

    /// How long the refusal stays up once the clip has arrived or been
    /// given up on.
    static let stay: Duration = .seconds(4.5)

    /// How long each source is given to answer.
    static let patience: TimeInterval = 6

    init() {}

    var body: some View {
        VStack(spacing: Theme.Grid.x3) {
            if let clip, !settings.reduceMotion {
                AnimatedImage(image: clip)
                    .aspectRatio(clip.size.width / max(clip.size.height, 1), contentMode: .fit)
                    .frame(maxWidth: 420)
                    .clipShape(Theme.Radius.innerShape)
                    .accessibilityHidden(true)
            } else {
                finger
            }

            VStack(spacing: Theme.Grid.x1) {
                Text("Ah ah ah! You didn't say the magic word.")
                    .font(Theme.Typography.sectionTitle)
                    .foregroundStyle(Color.white)
                Text("Purple stays locked. Back to the default.")
                    .font(Theme.Typography.body)
                    .foregroundStyle(Color.white.opacity(0.8))
            }
            .multilineTextAlignment(.center)
        }
        .padding(Theme.Grid.x3)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .onTapGesture {
            dismiss()
        }
        .presentationBackground(Color.black.opacity(0.9))
        .task {
            await fetchClip()
            try? await Task.sleep(for: Self.stay)
            if !Task.isCancelled {
                dismiss()
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Closes this.")
        .accessibilityIdentifier("magicWord")
    }

    /// The stand-in for the clip: a raised finger, wagging unless motion
    /// is reduced.
    private var finger: some View {
        Image(systemName: "hand.point.up.fill")
            .resizable()
            .scaledToFit()
            .frame(width: Theme.Grid.x8 * 2, height: Theme.Grid.x8 * 2)
            .foregroundStyle(Color.white)
            .rotationEffect(.degrees(settings.reduceMotion ? 0 : (wags ? 14 : -14)), anchor: .bottom)
            .animation(
                settings.reduceMotion ? nil : .easeInOut(duration: 0.35).repeatForever(autoreverses: true),
                value: wags
            )
            .onAppear {
                wags = true
            }
            .accessibilityHidden(true)
    }

    /// Fetches the clip from the first source that answers with one.
    private func fetchClip() async {
        guard !settings.reduceMotion else { return }
        for url in Self.sources {
            var request = URLRequest(url: url)
            request.timeoutInterval = Self.patience
            guard let (data, response) = try? await URLSession.shared.data(for: request),
                  (response as? HTTPURLResponse)?.statusCode == 200,
                  let image = AnimatedGIF.image(from: data)
            else { continue }
            clip = image
            return
        }
    }
}

/// A GIF's frames as an animated `UIImage`.
enum AnimatedGIF {
    /// The shortest delay a frame is given; a GIF that asks for less is
    /// played at this, as browsers do.
    static let defaultDelay: TimeInterval = 0.1

    /// `data` as an image that animates in a `UIImageView`: every frame,
    /// over the GIF's own total time. A single frame is a still; `nil`
    /// for anything that isn't an image.
    static func image(from data: Data) -> UIImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        var frames: [UIImage] = []
        var total: TimeInterval = 0
        for index in 0..<CGImageSourceGetCount(source) {
            guard let frame = CGImageSourceCreateImageAtIndex(source, index, nil) else { continue }
            frames.append(UIImage(cgImage: frame))
            total += delay(ofFrame: index, in: source)
        }
        guard let first = frames.first else { return nil }
        return frames.count == 1 ? first : UIImage.animatedImage(with: frames, duration: total)
    }

    /// A frame's delay as the GIF gives it, in seconds.
    static func delay(ofFrame index: Int, in source: CGImageSource) -> TimeInterval {
        let properties = CGImageSourceCopyPropertiesAtIndex(source, index, nil) as? [CFString: Any]
        let gif = properties?[kCGImagePropertyGIFDictionary] as? [CFString: Any]
        let unclamped = gif?[kCGImagePropertyGIFUnclampedDelayTime] as? Double
        let clamped = gif?[kCGImagePropertyGIFDelayTime] as? Double
        let delay = unclamped ?? clamped ?? defaultDelay
        return delay < 0.011 ? defaultDelay : delay
    }
}

/// An animated `UIImage` playing, sized by its frame.
private struct AnimatedImage: UIViewRepresentable {
    let image: UIImage

    func makeUIView(context: Context) -> UIImageView {
        let view = UIImageView(image: image)
        view.contentMode = .scaleAspectFit
        // Sized by SwiftUI's frame, not by the clip's pixels.
        view.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        view.setContentCompressionResistancePriority(.defaultLow, for: .vertical)
        view.setContentHuggingPriority(.defaultLow, for: .horizontal)
        view.setContentHuggingPriority(.defaultLow, for: .vertical)
        return view
    }

    func updateUIView(_ view: UIImageView, context: Context) {
        if view.image !== image {
            view.image = image
        }
    }
}

#Preview {
    NavigationStack {
        ThemeSettingsView()
    }
}
