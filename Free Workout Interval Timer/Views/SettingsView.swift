//
//  SettingsView.swift
//  Free Workout Interval Timer
//

import SwiftUI

struct SettingsView: View {
    @AppStorage(AppSettingsKeys.keepScreenAwake) private var keepScreenAwake = true
    @AppStorage(AppSettingsKeys.hapticsEnabled) private var hapticsEnabled = true
    @AppStorage(AppSettingsKeys.warmupDuration) private var warmupDuration = AppSettingsDefaults.warmupDuration
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Toggle("Keep screen awake during workout", isOn: $keepScreenAwake)
                    Toggle("Haptic feedback", isOn: $hapticsEnabled)
                } footer: {
                    Text("Cue sounds keep playing even if your screen locks or the app is in the background. Turning off \"keep screen awake\" just lets the screen dim/lock normally during a workout.")
                }

                Section {
                    DurationWheelField(title: "Warmup Timer", duration: $warmupDuration, minuteRange: 0...15)
                } footer: {
                    Text("A \"Get Ready\" countdown before the first set of every workout. Set to 0 to skip it.")
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                }
            }
        }
    }
}

#Preview {
    SettingsView()
}
