//
//  SettingsView.swift
//  Free Workout Interval Timer
//

import SwiftUI

struct SettingsView: View {
    @AppStorage(AppSettingsKeys.keepScreenAwake) private var keepScreenAwake = true
    @AppStorage(AppSettingsKeys.hapticsEnabled) private var hapticsEnabled = true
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
