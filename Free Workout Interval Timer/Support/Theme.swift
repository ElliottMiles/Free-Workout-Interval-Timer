//
//  Theme.swift
//  Free Workout Interval Timer
//
//  The app's "Bold & Energetic" visual identity: a dark wine-black world with
//  a hot flare/amber brand accent, plus a cool volt/teal counterpart used
//  specifically for rest phases during a workout.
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

enum AppTheme {
    // MARK: Base app chrome (list, forms, settings)

    static let background = Color(hex: 0x2B0F1A)
    static let surface = Color(hex: 0x3A1420)
    static let surfaceElevated = Color(hex: 0x4A1B2C)
    static let surfaceBorder = Color.white.opacity(0.12)
    static let divider = Color.white.opacity(0.08)

    // MARK: Text

    static let textPrimary = Color(hex: 0xFFF4EA)
    static let textSecondary = Color.white.opacity(0.62)
    static let textFaint = Color.white.opacity(0.32)

    // MARK: Warm brand accent (work phase / primary actions)

    static let flare = Color(hex: 0xFF5F3D)
    static let amber = Color(hex: 0xFFB84D)
    static let flareGradient = LinearGradient(
        colors: [flare, amber],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    // MARK: Cool accent (rest phase)

    static let volt = Color(hex: 0x33D6C0)
    static let voltDeep = Color(hex: 0x1E9C8C)
    static let voltGradient = LinearGradient(
        colors: [voltDeep, volt],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )
}

/// The three moods the active-workout screen can be in. Each carries its own
/// background bloom, glow color, and ring gradient.
enum WorkoutMood: Equatable {
    case work
    case rest
    case celebration

    var background: some ShapeStyle {
        switch self {
        case .work:
            RadialGradient(
                colors: [Color(hex: 0x6B1A2E), Color(hex: 0x3A0F1E), Color(hex: 0x2B0F1A)],
                center: .top, startRadius: 0, endRadius: 460
            )
        case .rest:
            RadialGradient(
                colors: [Color(hex: 0x123A44), Color(hex: 0x0F2430), Color(hex: 0x0D1B24)],
                center: .top, startRadius: 0, endRadius: 460
            )
        case .celebration:
            RadialGradient(
                colors: [Color(hex: 0x5C3612), Color(hex: 0x3A230C), Color(hex: 0x2B0F1A)],
                center: .top, startRadius: 0, endRadius: 460
            )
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

/// A secondary, outlined button style for less prominent actions.
struct OutlinedButtonStyle: ButtonStyle {
    var isFullWidth: Bool = true

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(.body, design: .rounded).weight(.semibold))
            .foregroundStyle(AppTheme.textPrimary)
            .frame(maxWidth: isFullWidth ? .infinity : nil)
            .padding(.vertical, 14)
            .background(
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .strokeBorder(AppTheme.surfaceBorder, lineWidth: 1.5)
            )
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}
