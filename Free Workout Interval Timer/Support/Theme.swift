//
//  Theme.swift
//  Free Workout Interval Timer
//
//  The app's "Bold & Energetic" visual identity: a dark world with a hot
//  work-phase accent and a cooler counterpart used specifically for rest
//  phases during a workout. The user picks one of several color themes in
//  Settings ("Classic" is the original wine-black/flare/teal look).
//

import SwiftUI

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        let red = Double((hex >> 16) & 0xFF) / 255
        let green = Double((hex >> 8) & 0xFF) / 255
        let blue = Double(hex & 0xFF) / 255
        self.init(.sRGB, red: red, green: green, blue: blue, opacity: opacity)
    }
}

/// The color schemes a user can pick in Settings. `classic` is the app's
/// original look; the rest swap in a different work/rest color pair while
/// keeping the same dark, bold layout.
enum AppThemeChoice: String, CaseIterable, Identifiable {
    case classic
    case forest
    case ocean
    case bloom
    case twilight

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .classic: "Classic"
        case .forest: "Forest"
        case .ocean: "Ocean"
        case .bloom: "Bloom"
        case .twilight: "Twilight"
        }
    }

    var palette: ThemePalette {
        switch self {
        case .classic: .classic
        case .forest: .forest
        case .ocean: .ocean
        case .bloom: .bloom
        case .twilight: .twilight
        }
    }
}

/// Every color that changes from one theme to the next.
///
/// `flare`/`amber` are the work-phase pair (and the app's primary accent);
/// `volt`/`voltDeep` are the rest-phase pair. The names are historical — they
/// describe the role, not the hue.
struct ThemePalette {
    let background: Color
    let surface: Color
    let surfaceElevated: Color
    let textPrimary: Color
    let flare: Color
    let amber: Color
    let volt: Color
    let voltDeep: Color
    /// Radial background blooms for the active-workout screen (and Home):
    /// top highlight, middle, and the base the bloom fades into.
    let workBloom: [Color]
    let restBloom: [Color]
    let celebrationBloom: [Color]

    private init(
        background: UInt32, surface: UInt32, surfaceElevated: UInt32, textPrimary: UInt32,
        flare: UInt32, amber: UInt32, volt: UInt32, voltDeep: UInt32,
        workBloom: [UInt32], restBloom: [UInt32], celebrationBloom: [UInt32]
    ) {
        self.background = Color(hex: background)
        self.surface = Color(hex: surface)
        self.surfaceElevated = Color(hex: surfaceElevated)
        self.textPrimary = Color(hex: textPrimary)
        self.flare = Color(hex: flare)
        self.amber = Color(hex: amber)
        self.volt = Color(hex: volt)
        self.voltDeep = Color(hex: voltDeep)
        self.workBloom = workBloom.map { Color(hex: $0) }
        self.restBloom = restBloom.map { Color(hex: $0) }
        self.celebrationBloom = celebrationBloom.map { Color(hex: $0) }
    }

    static let classic = ThemePalette(
        background: 0x2B0F1A, surface: 0x3A1420, surfaceElevated: 0x4A1B2C, textPrimary: 0xFFF4EA,
        flare: 0xFF5F3D, amber: 0xFFB84D, volt: 0x33D6C0, voltDeep: 0x1E9C8C,
        workBloom: [0x6B1A2E, 0x3A0F1E, 0x2B0F1A],
        restBloom: [0x123A44, 0x0F2430, 0x0D1B24],
        celebrationBloom: [0x5C3612, 0x3A230C, 0x2B0F1A]
    )

    static let forest = ThemePalette(
        background: 0x0E1F16, surface: 0x16291E, surfaceElevated: 0x1F3828, textPrimary: 0xF0F8F2,
        flare: 0x1F8F55, amber: 0x4DB87B, volt: 0xB9D1B0, voltDeep: 0x8FAE86,
        workBloom: [0x14522F, 0x0F3321, 0x0E1F16],
        restBloom: [0x2B3D2E, 0x1B2A20, 0x131E18],
        celebrationBloom: [0x24603A, 0x163D25, 0x0E1F16]
    )

    static let ocean = ThemePalette(
        background: 0x0A1626, surface: 0x102238, surfaceElevated: 0x17304E, textPrimary: 0xEEF5FF,
        flare: 0x3A86F7, amber: 0x69B0FF, volt: 0xBDE6FF, voltDeep: 0x74C8F2,
        workBloom: [0x12408A, 0x0C2550, 0x0A1626],
        restBloom: [0x1B5A78, 0x113447, 0x0A1D2B],
        celebrationBloom: [0x1B5CB0, 0x0F346C, 0x0A1626]
    )

    static let bloom = ThemePalette(
        background: 0x2A0E22, surface: 0x3A1530, surfaceElevated: 0x4D1D3F, textPrimary: 0xFFF0F6,
        flare: 0xFF4D94, amber: 0xFF8FBA, volt: 0xFFD1DF, voltDeep: 0xF7A8C2,
        workBloom: [0x7A1B55, 0x45123A, 0x2A0E22],
        restBloom: [0x5C2A45, 0x3A1A2F, 0x23111B],
        celebrationBloom: [0x8C2561, 0x52153F, 0x2A0E22]
    )

    static let twilight = ThemePalette(
        background: 0x130F2B, surface: 0x1D1840, surfaceElevated: 0x2A2358, textPrimary: 0xF3F0FF,
        flare: 0x8F63FA, amber: 0xB190FF, volt: 0xDDD4F6, voltDeep: 0xB9ACE8,
        workBloom: [0x3D2490, 0x251659, 0x130F2B],
        restBloom: [0x3A3560, 0x252145, 0x17132B],
        celebrationBloom: [0x4D2FAB, 0x2E1B6B, 0x130F2B]
    )
}

enum AppTheme {
    /// The theme chosen in Settings. Read straight from `UserDefaults` (the
    /// same store `@AppStorage` writes to) so every `AppTheme.*` lookup below
    /// follows the current choice without each call site needing to know
    /// about it. Screens pick up a change when they're rebuilt — see
    /// `HomeView` and `SettingsView`, which rebuild their content on change.
    static var current: AppThemeChoice {
        AppThemeChoice(rawValue: UserDefaults.standard.string(forKey: AppSettingsKeys.appTheme) ?? "") ?? .classic
    }

    private static var palette: ThemePalette { current.palette }

    // MARK: Base app chrome (list, forms, settings)

    static var background: Color { palette.background }
    static var surface: Color { palette.surface }
    static var surfaceElevated: Color { palette.surfaceElevated }
    static let surfaceBorder = Color.white.opacity(0.12)
    static let divider = Color.white.opacity(0.08)

    // MARK: Text

    static var textPrimary: Color { palette.textPrimary }
    static let textSecondary = Color.white.opacity(0.62)
    static let textFaint = Color.white.opacity(0.32)

    // MARK: Work-phase accent (primary actions)

    static var flare: Color { palette.flare }
    static var amber: Color { palette.amber }
    static var flareGradient: LinearGradient {
        LinearGradient(
            colors: [flare, amber],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    // MARK: Rest-phase accent

    static var volt: Color { palette.volt }
    static var voltDeep: Color { palette.voltDeep }
    static var voltGradient: LinearGradient {
        LinearGradient(
            colors: [voltDeep, volt],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    fileprivate static func bloom(_ colors: [Color]) -> RadialGradient {
        RadialGradient(colors: colors, center: .top, startRadius: 0, endRadius: 460)
    }

    fileprivate static var workBloom: RadialGradient { bloom(palette.workBloom) }
    fileprivate static var restBloom: RadialGradient { bloom(palette.restBloom) }
    fileprivate static var celebrationBloom: RadialGradient { bloom(palette.celebrationBloom) }
}

/// The three moods the active-workout screen can be in. Each carries its own
/// background bloom, glow color, and ring gradient.
enum WorkoutMood: Equatable {
    case work
    case rest
    case celebration

    var background: RadialGradient {
        switch self {
        case .work: AppTheme.workBloom
        case .rest: AppTheme.restBloom
        case .celebration: AppTheme.celebrationBloom
        }
    }

    var ringGradient: LinearGradient {
        switch self {
        case .work, .celebration:
            AppTheme.flareGradient
        case .rest:
            AppTheme.voltGradient
        }
    }

    var glowColor: Color {
        switch self {
        case .work, .celebration:
            AppTheme.flare
        case .rest:
            AppTheme.volt
        }
    }
}

/// The dark, bordered "card" surface used throughout the app in place of
/// stock Form/List row backgrounds.
struct ThemedCard: ViewModifier {
    var padding: CGFloat = 16

    func body(content: Content) -> some View {
        content
            .padding(padding)
            .background(
                RoundedRectangle(cornerRadius: 20, style: .continuous)
                    .fill(AppTheme.surface)
                    .overlay(
                        RoundedRectangle(cornerRadius: 20, style: .continuous)
                            .strokeBorder(AppTheme.surfaceBorder, lineWidth: 1)
                    )
            )
    }
}

extension View {
    func themedCard(padding: CGFloat = 16) -> some View {
        modifier(ThemedCard(padding: padding))
    }
}

/// A small pill showing a live value (e.g. a duration), filled with the
/// brand gradient.
struct ValueChip: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(.subheadline, design: .rounded).weight(.bold))
            .monospacedDigit()
            .foregroundStyle(AppTheme.background)
            .padding(.horizontal, 12)
            .padding(.vertical, 5)
            .background(AppTheme.flareGradient, in: Capsule())
    }
}

/// The app's primary call-to-action button style: a gradient fill (flare/amber
/// by default; pass `gradient` for a different one, e.g. the volt/teal pair).
struct GlowButtonStyle: ButtonStyle {
    var isFullWidth: Bool = true
    var gradient: LinearGradient = AppTheme.flareGradient

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.body, design: .rounded).weight(.bold))
            .foregroundStyle(AppTheme.background)
            .frame(maxWidth: isFullWidth ? .infinity : nil)
            .padding(.horizontal, 28)
            .padding(.vertical, 14)
            .background(gradient, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .opacity(configuration.isPressed ? 0.85 : 1)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
    }
}
