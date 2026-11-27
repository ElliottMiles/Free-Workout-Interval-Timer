//
//  ReminderTimePickerSheet.swift
//  Free Workout Interval Timer
//
//  A modal sheet wrapping ClockTimeWheelField, presented whenever the user
//  taps a day in a workout's Reminders section. Mirrors DurationPickerSheet.
//

import SwiftUI

struct ReminderTimePickerSheet: View {
    let title: String
    @Binding var time: ReminderTime

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                Rectangle()
                    .fill(WorkoutMood.work.background)
                    .ignoresSafeArea()

                VStack(spacing: 32) {
                    Text(time.displayString)
                        .font(.system(size: 56, weight: .black, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(AppTheme.textPrimary)
                        .padding(.top, 24)

                    ClockTimeWheelField(time: $time)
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
