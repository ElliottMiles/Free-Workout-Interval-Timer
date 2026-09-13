//
//  SettingsView.swift
//  Free Workout Interval Timer
//

import SwiftUI

private enum SettingsSheet: Identifiable, Hashable {
    case warmup
    case cooldown

    var id: Self { self }
}

struct SettingsView: View {
    @AppStorage(AppSettingsKeys.keepScreenAwake) private var keepScreenAwake = true
    @AppStorage(AppSettingsKeys.hapticsEnabled) private var hapticsEnabled = true
    @AppStorage(AppSettingsKeys.warmupDuration) private var warmupDuration = AppSettingsDefaults.warmupDuration
    @AppStorage(AppSettingsKeys.cooldownDuration) private var cooldownDuration = AppSettingsDefaults.cooldownDuration
    @AppStorage(AppSettingsKeys.cueVolume) private var cueVolume = AppSettingsDefaults.cueVolume
    @Environment(\.dismiss) private var dismiss
    @State private var activeSheet: SettingsSheet?

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.background.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        VStack(spacing: 14) {
                            Toggle("Keep screen awake during workout", isOn: $keepScreenAwake)
                            Rectangle().fill(AppTheme.divider).frame(height: 1)
                            Toggle("Haptic feedback", isOn: $hapticsEnabled)
                        }
                        .tint(AppTheme.flare)
                        .font(.system(.body, design: .rounded).weight(.semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                        .themedCard()

                        footer("Cue sounds keep playing even if your screen locks or the app is in the background. Turning off \u{201c}keep screen awake\u{201d} just lets the screen dim/lock normally during a workout.")

                        sectionLabel("Cue Volume")
                            .padding(.top, 8)
                        HStack(spacing: 14) {
                            Image(systemName: "speaker.fill")
                                .foregroundStyle(AppTheme.textSecondary)
                            Slider(value: $cueVolume, in: 0...1)
                                .tint(AppTheme.flare)
                            Image(systemName: "speaker.wave.3.fill")
                                .foregroundStyle(AppTheme.textSecondary)
                        }
                        .themedCard()

                        footer("Cue sounds play alongside any music or other audio you already have playing, instead of interrupting it. Turn this up if cues get lost under loud music.")

                        sectionLabel("Warmup & Cooldown")
                            .padding(.top, 8)
                        VStack(spacing: 14) {
                            DurationRow(label: "Warmup Timer", duration: warmupDuration) {
                                activeSheet = .warmup
                            }
                            Rectangle().fill(AppTheme.divider).frame(height: 1)
                            DurationRow(label: "Cooldown Timer", duration: cooldownDuration) {
                                activeSheet = .cooldown
                            }
                        }
                        .themedCard()

                        footer("A \u{201c}Get Ready\u{201d} countdown before the first set, and a rest period after the last round. Set either to 0 to skip it.")
                    }
                    .padding()
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Done") { dismiss() }
                        .fontWeight(.bold)
                        .tint(AppTheme.flare)
                }
            }
            .sheet(item: $activeSheet) { sheet in
                switch sheet {
                case .warmup:
                    DurationPickerSheet(title: "Warmup Timer", duration: $warmupDuration, minuteRange: 0...15)
                case .cooldown:
                    DurationPickerSheet(title: "Cooldown Timer", duration: $cooldownDuration, minuteRange: 0...15)
                }
            }
        }
    }

    private func sectionLabel(_ text: String) -> some View {
        Text(text.uppercased())
            .font(.system(.caption, design: .rounded).weight(.bold))
            .tracking(1)
            .foregroundStyle(AppTheme.textSecondary)
            .padding(.horizontal, 4)
    }

    private func footer(_ text: String) -> some View {
        Text(text)
            .font(.footnote)
            .foregroundStyle(AppTheme.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 4)
    }
}

#Preview {
    SettingsView()
}
