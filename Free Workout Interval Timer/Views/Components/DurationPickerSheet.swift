//
//  DurationPickerSheet.swift
//  Free Workout Interval Timer
//
//  A modal sheet wrapping DurationWheelField with a live value readout,
//  presented whenever the user taps a DurationRow.
//

import SwiftUI

struct DurationPickerSheet: View {
    let title: String
    @Binding var duration: TimeInterval
    var minuteRange: ClosedRange<Int> = 0...30

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                Rectangle()
                    .fill(WorkoutMood.work.background)
                    .ignoresSafeArea()

                VStack(spacing: 32) {
                    Text(duration.minutesSecondsString)
                        .font(.system(size: 56, weight: .black, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(AppTheme.textPrimary)
                        .padding(.top, 24)

                    DurationWheelField(duration: $duration, minuteRange: minuteRange)
                        .padding(.horizontal, 24)

                    Spacer(minLength: 0)
                }
            }
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") {
                        dismiss()
                    }
                    .fontWeight(.bold)
                    .tint(AppTheme.flare)
                }
            }
        }
        .presentationDetents([.medium])
    }
}
