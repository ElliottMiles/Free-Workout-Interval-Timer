//
//  SettingsView.swift
//  Free Workout Interval Timer
//

import SwiftUI
import AVFoundation
import UIKit

private enum SettingsSheet: Identifiable, Hashable {
    case warmup
    case cooldown

    var id: Self { self }
}

struct SettingsView: View {
    @AppStorage(AppSettingsKeys.appTheme) private var theme = AppThemeChoice.classic
    @AppStorage(AppSettingsKeys.keepScreenAwake) private var keepScreenAwake = true
    @AppStorage(AppSettingsKeys.hapticsEnabled) private var hapticsEnabled = true
    @AppStorage(AppSettingsKeys.warmupDuration) private var warmupDuration = AppSettingsDefaults.warmupDuration
    @AppStorage(AppSettingsKeys.cooldownDuration) private var cooldownDuration = AppSettingsDefaults.cooldownDuration
    @AppStorage(AppSettingsKeys.cueVolume) private var cueVolume = AppSettingsDefaults.cueVolume
    @AppStorage(AppSettingsKeys.voiceAnnouncementsEnabled) private var voiceAnnouncementsEnabled = AppSettingsDefaults.voiceAnnouncementsEnabled
    @AppStorage(AppSettingsKeys.announceBeforeCountdown) private var announceBeforeCountdown = AppSettingsDefaults.announceBeforeCountdown
    @AppStorage(AppSettingsKeys.voiceIdentifier) private var voiceIdentifier = AppSettingsDefaults.voiceIdentifier
    @Environment(\.dismiss) private var dismiss
    @State private var activeSheet: SettingsSheet?
    @State private var showingVoicePicker = false

    var body: some View {
        NavigationStack {
            ZStack {
                AppTheme.background.ignoresSafeArea()

                ScrollView {
                    VStack(alignment: .leading, spacing: 10) {
                        sectionLabel("Workout Settings")
                        VStack(spacing: 14) {
                            themeRow
                            Rectangle().fill(AppTheme.divider).frame(height: 1)
                            Toggle("Keep screen awake during workout", isOn: $keepScreenAwake)
                            Rectangle().fill(AppTheme.divider).frame(height: 1)
                            Toggle("Haptic feedback", isOn: $hapticsEnabled)
                        }
                        .tint(AppTheme.flare)
                        .font(.system(.body, design: .rounded).weight(.semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                        .themedCard()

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

                        sectionLabel("Voice Announcements")
                            .padding(.top, 8)
                        VStack(spacing: 14) {
                            Toggle("Announce Segments", isOn: $voiceAnnouncementsEnabled)
                            if voiceAnnouncementsEnabled {
                                Rectangle().fill(AppTheme.divider).frame(height: 1)
                                Toggle("Announce Before Countdown", isOn: $announceBeforeCountdown)
                                Rectangle().fill(AppTheme.divider).frame(height: 1)
                                Button {
                                    showingVoicePicker = true
                                } label: {
                                    HStack {
                                        Text("Voice")
                                        Spacer()
                                        Text(currentVoiceName)
                                            .foregroundStyle(AppTheme.textSecondary)
                                        Image(systemName: "chevron.right")
                                            .font(.caption.weight(.bold))
                                            .foregroundStyle(AppTheme.textFaint)
                                    }
                                    .contentShape(Rectangle())
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .tint(AppTheme.flare)
                        .font(.system(.body, design: .rounded).weight(.semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                        .themedCard()

                        sectionLabel("About")
                            .padding(.top, 8)
                        VStack(spacing: 14) {
                            Button {
                                openAppStoreReview()
                            } label: {
                                HStack {
                                    Text("Rate the App")
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(AppTheme.textFaint)
                                }
                                .contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                        }
                        .font(.system(.body, design: .rounded).weight(.semibold))
                        .foregroundStyle(AppTheme.textPrimary)
                        .themedCard()
                    }
                    .padding()
                    // Rebuild the rows when the theme changes so every
                    // AppTheme color is re-read (scroll position is kept).
                    .id(theme)
                }
            }
            .tint(AppTheme.flare)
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
            .navigationDestination(isPresented: $showingVoicePicker) {
                VoicePickerView(selectedIdentifier: $voiceIdentifier)
            }
        }
    }

    /// "Theme" row: tapping opens a menu of theme names; the choice applies
    /// immediately.
    private var themeRow: some View {
        Menu {
            Picker("Theme", selection: $theme) {
                ForEach(AppThemeChoice.allCases) { choice in
                    Text(choice.displayName).tag(choice)
                }
            }
        } label: {
            HStack {
                Text("Theme")
                    .foregroundStyle(AppTheme.textPrimary)
                Spacer()
                Text(theme.displayName)
                    .foregroundStyle(AppTheme.textSecondary)
                Image(systemName: "chevron.up.chevron.down")
                    .font(.caption.weight(.bold))
                    .foregroundStyle(AppTheme.textFaint)
            }
            .contentShape(Rectangle())
        }
    }

    private func openAppStoreReview() {
        guard let url = URL(string: "https://apps.apple.com/app/id6812917917?action=write-review") else { return }
        UIApplication.shared.open(url)
    }

    private var currentVoiceName: String {
        if !voiceIdentifier.isEmpty, let voice = AVSpeechSynthesisVoice(identifier: voiceIdentifier) {
            return voice.name
        }
        return "Default"
    }

    private func sectionLabel(_ text: String) -> some View {
        Text(text.uppercased())
            .font(.system(.caption, design: .rounded).weight(.bold))
            .tracking(1)
            .foregroundStyle(AppTheme.textSecondary)
            .padding(.horizontal, 4)
    }
}

#Preview {
    SettingsView()
}
