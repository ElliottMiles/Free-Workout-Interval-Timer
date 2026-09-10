//
//  SettingsView.swift
//  Free Workout Interval Timer
//

import SwiftUI

struct SettingsView: View {
    @AppStorage(AppSettingsKeys.keepScreenAwake) private var keepScreenAwake = true
    @AppStorage(AppSettingsKeys.hapticsEnabled) private var hapticsEnabled = true
    @AppStorage(AppSettingsKeys.warmupDuration) private var warmupDuration = AppSettingsDefaults.warmupDuration
    @AppStorage(AppSettingsKeys.cooldownDuration) private var cooldownDuration = AppSettingsDefaults.cooldownDuration
    @AppStorage(AppSettingsKeys.cueVolume) private var cueVolume = AppSettingsDefaults.cueVolume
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
                    HStack(spacing: 12) {
                        Image(systemName: "speaker.fill")
                            .foregroundStyle(.secondary)
                        Slider(value: $cueVolume, in: 0...1)
                        Image(systemName: "speaker.wave.3.fill")
                            .foregroundStyle(.secondary)
                    }
                } header: {
                    Text("Cue Volume")
                } footer: {
                    Text("Cue sounds play alongside any music or other audio you already have playing, instead of interrupting it. Turn this up if cues get lost under loud music.")
                }

                Section {
                    DurationWheelField(title: "Warmup Timer", duration: $warmupDuration, minuteRange: 0...15)
                } footer: {
                    Text("A \"Get Ready\" countdown before the first set of every workout. Set to 0 to skip it.")
                }

                Section {
                    DurationWheelField(title: "Cooldown Timer", duration: $cooldownDuration, minuteRange: 0...15)
                } footer: {
                    Text("A rest period played after the last round of every workout. Defaults to off — set to 0 to skip it.")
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
