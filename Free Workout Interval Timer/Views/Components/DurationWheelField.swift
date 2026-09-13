//
//  DurationWheelField.swift
//  Free Workout Interval Timer
//
//  A minutes:seconds wheel picker styled to match the app's Bold & Energetic
//  identity: bigger digits, unit captions under each column, and a glowing
//  selection band standing in for the native picker's plain highlight.
//

import SwiftUI

struct DurationWheelField: View {
    @Binding var duration: TimeInterval
    var minuteRange: ClosedRange<Int> = 0...30

    private var minutesBinding: Binding<Int> {
        Binding(
            get: { Int(duration) / 60 },
            set: { newMinutes in
                let seconds = Int(duration) % 60
                duration = TimeInterval(newMinutes * 60 + seconds)
            }
        )
    }

    private var secondsBinding: Binding<Int> {
        Binding(
            get: { Int(duration) % 60 },
            set: { newSeconds in
                let minutes = Int(duration) / 60
                duration = TimeInterval(minutes * 60 + newSeconds)
            }
        )
    }

    var body: some View {
        HStack(spacing: 0) {
            wheelColumn(selection: minutesBinding, values: Array(minuteRange), unit: "min")
            wheelColumn(selection: secondsBinding, values: Array(0..<60), unit: "sec")
        }
        .frame(height: 150)
    }

    private func wheelColumn(selection: Binding<Int>, values: [Int], unit: String) -> some View {
        VStack(spacing: 0) {
            ZStack {
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .fill(AppTheme.flare.opacity(0.16))
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(AppTheme.flareGradient, lineWidth: 1)
                    )
                    .frame(height: 38)
                    .allowsHitTesting(false)

                Picker(unit, selection: selection) {
                    ForEach(values, id: \.self) { value in
                        Text("\(value)")
                            .font(.system(.title2, design: .rounded).weight(.bold))
                            .foregroundStyle(AppTheme.textPrimary)
                            .tag(value)
                    }
                }
                .pickerStyle(.wheel)
                .labelsHidden()
            }

            Text(unit)
                .font(.system(.caption, design: .rounded).weight(.bold))
                .tracking(0.8)
                .textCase(.uppercase)
                .foregroundStyle(AppTheme.textSecondary)
                .padding(.top, 6)
        }
    }
}
