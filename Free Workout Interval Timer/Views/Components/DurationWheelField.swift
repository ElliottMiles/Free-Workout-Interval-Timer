//
//  DurationWheelField.swift
//  Free Workout Interval Timer
//
//  A labeled minutes:seconds wheel picker for entering a duration.
//

import SwiftUI

struct DurationWheelField: View {
    let title: String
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
        VStack(alignment: .leading, spacing: 2) {
            HStack {
                Text(title)
                Spacer()
                Text(duration.minutesSecondsString)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }

            HStack(spacing: 0) {
                Picker("Minutes", selection: minutesBinding) {
                    ForEach(minuteRange, id: \.self) { minute in
                        Text("\(minute) min").tag(minute)
                    }
                }
                .pickerStyle(.wheel)

                Picker("Seconds", selection: secondsBinding) {
                    ForEach(0..<60, id: \.self) { second in
                        Text("\(second) sec").tag(second)
                    }
                }
                .pickerStyle(.wheel)
            }
            .frame(height: 110)
        }
        .padding(.vertical, 4)
    }
}
