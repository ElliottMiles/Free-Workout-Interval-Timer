//
//  ClockTimeWheelField.swift
//  Free Workout Interval Timer
//
//  An hour / minute / AM-PM wheel picker for setting a reminder's time,
//  styled to match DurationWheelField's glowing-selection-band treatment.
//

import SwiftUI

struct ClockTimeWheelField: View {
    @Binding var time: ReminderTime

    private var hour12Binding: Binding<Int> {
        Binding(
            get: {
                let hour = time.hour % 12
                return hour == 0 ? 12 : hour
            },
            set: { newHour12 in
                let isPM = time.hour >= 12
                time.hour = (newHour12 % 12) + (isPM ? 12 : 0)
            }
        )
    }

    private var minuteBinding: Binding<Int> {
        Binding(
            get: { time.minute },
            set: { time.minute = $0 }
        )
    }

    private var periodBinding: Binding<String> {
        Binding(
            get: { time.hour >= 12 ? "PM" : "AM" },
            set: { newPeriod in
                var hour = time.hour % 12
                if newPeriod == "PM" { hour += 12 }
                time.hour = hour
            }
        )
    }

    var body: some View {
        HStack(spacing: 0) {
            wheelColumn(selection: hour12Binding, values: Array(1...12), unit: "hour") { "\($0)" }
            wheelColumn(selection: minuteBinding, values: Array(0..<60), unit: "min") { String(format: "%02d", $0) }
            wheelColumn(selection: periodBinding, values: ["AM", "PM"], unit: "") { $0 }
        }
        .frame(height: 150)
    }

    private func wheelColumn<Value: Hashable>(
        selection: Binding<Value>,
        values: [Value],
        unit: String,
        label: @escaping (Value) -> String
    ) -> some View {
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
                        Text(label(value))
                            .font(.system(.title2, design: .rounded).weight(.bold))
                            .foregroundStyle(AppTheme.textPrimary)
                            .tag(value)
                    }
                }
                .pickerStyle(.wheel)
                .labelsHidden()
            }

            // Always rendered (even when empty) so every column reserves the
            // same caption height and the wheels line up horizontally.
            Text(unit)
                .font(.system(.caption, design: .rounded).weight(.bold))
                .tracking(0.8)
                .textCase(.uppercase)
                .foregroundStyle(AppTheme.textSecondary)
                .padding(.top, 6)
        }
    }
}
