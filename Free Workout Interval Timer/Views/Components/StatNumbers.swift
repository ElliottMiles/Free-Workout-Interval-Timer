//
//  StatNumbers.swift
//  Free Workout Interval Timer
//
//  The big gradient figures used on the Home "This week" card and the History
//  screen.
//

import SwiftUI

/// A large gradient number such as a workout count.
struct BigNumberText: View {
    let value: Int
    var size: CGFloat = 38

    var body: some View {
        Text("\(value)")
            .font(.system(size: size, weight: .heavy, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(AppTheme.flareGradient)
    }
}

/// A large gradient duration such as "1h 55m" or "42m", with small units.
struct BigDurationText: View {
    let seconds: TimeInterval
    var size: CGFloat = 38

    var body: some View {
        let minutes = HistoryFormat.wholeMinutes(seconds)
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            if minutes >= 60 {
                part("\(minutes / 60)", unit: "h")
            }
            part("\(minutes % 60)", unit: "m")
        }
        .foregroundStyle(AppTheme.flareGradient)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(HistoryFormat.duration(seconds))
    }

    private func part(_ number: String, unit: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 1) {
            Text(number)
                .font(.system(size: size, weight: .heavy, design: .rounded))
                .monospacedDigit()
            Text(unit)
                .font(.system(size: size * 0.47, weight: .bold, design: .rounded))
        }
    }
}
