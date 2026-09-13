//
//  VoicePickerView.swift
//  Free Workout Interval Timer
//
//  Lists installed voices for segment announcements. Tapping a row selects
//  it and immediately speaks a short preview in that voice.
//

import SwiftUI
import AVFoundation

struct VoicePickerView: View {
    @Binding var selectedIdentifier: String

    @State private var previewer = VoiceAnnouncer()
    private let voices = VoiceAnnouncer.availableVoices()

    var body: some View {
        ZStack {
            AppTheme.background.ignoresSafeArea()
            List {
                Section {
                    row(name: "Default", identifier: "")
                }
                Section {
                    ForEach(voices, id: \.identifier) { voice in
                        row(name: voice.name, identifier: voice.identifier)
                    }
                } footer: {
                    Text("Tap a voice to preview it.")
                        .foregroundStyle(AppTheme.textSecondary)
                }
            }
            .scrollContentBackground(.hidden)
            .listRowSeparatorTint(AppTheme.divider)
        }
        .navigationTitle("Voice")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func row(name: String, identifier: String) -> some View {
        Button {
            selectedIdentifier = identifier
            previewer.isEnabled = true
            previewer.voiceIdentifier = identifier
            previewer.announce("Push-ups")
        } label: {
            HStack {
                Text(name)
                    .font(.system(.body, design: .rounded).weight(.semibold))
                    .foregroundStyle(AppTheme.textPrimary)
                Spacer()
                if selectedIdentifier == identifier {
                    Image(systemName: "checkmark")
                        .font(.body.weight(.bold))
                        .foregroundStyle(AppTheme.flare)
                }
            }
        }
        .listRowBackground(AppTheme.surface)
    }
}

#Preview {
    NavigationStack {
        VoicePickerView(selectedIdentifier: .constant(""))
    }
    .preferredColorScheme(.dark)
}
