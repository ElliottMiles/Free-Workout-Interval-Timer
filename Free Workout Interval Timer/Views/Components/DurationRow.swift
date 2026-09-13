//
//  DurationRow.swift
//  Free Workout Interval Timer
//
//  A tappable row showing a duration setting's current value; tapping opens
//  a DurationPickerSheet to change it. Used wherever a workout timing value
//  is configured (workout setup, app settings).
//

import SwiftUI

struct DurationRow: View {
    let label: String
    let duration: TimeInterval
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack {
                Text(label)
                    .font(.system(.body, design: .rounded).weight(.semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                Spacer()
                ValueChip(text: duration.minutesSecondsString)
                Image(systemName: "chevron.right")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(AppTheme.textFaint)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
