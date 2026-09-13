//
//  VoiceAnnouncer.swift
//  Free Workout Interval Timer
//
//  Speaks each segment's title (an exercise name, "Rest", "Get Ready",
//  "Cooldown", or the default "Set N" label) as it starts.
//

import AVFoundation

@MainActor
final class VoiceAnnouncer {
    private let synthesizer = AVSpeechSynthesizer()

    var isEnabled = false
    var voiceIdentifier = ""

    func announce(_ text: String) {
        guard isEnabled, !text.isEmpty else { return }
        let utterance = AVSpeechUtterance(string: text)
        utterance.voice = Self.voice(for: voiceIdentifier)
        utterance.preUtteranceDelay = 0.3
        synthesizer.speak(utterance)
    }

    func stop() {
        synthesizer.stopSpeaking(at: .immediate)
    }

    static func voice(for identifier: String) -> AVSpeechSynthesisVoice? {
        if !identifier.isEmpty, let voice = AVSpeechSynthesisVoice(identifier: identifier) {
            return voice
        }
        return AVSpeechSynthesisVoice(language: AVSpeechSynthesisVoice.currentLanguageCode())
    }

    /// A few practical voices to always list first, if installed.
    private static let favoriteOrder = ["Daniel", "Fred", "Karen", "Samantha"]

    /// The system ships a lot of novelty voices (Bubbles, Bad News, Wobble,
    /// etc.) alongside plain, practical-sounding ones. We hide only these —
    /// any other voice the user has installed (including ones downloaded
    /// later, like a new Enhanced/Premium voice) shows up automatically.
    private static let blockedVoiceNames: Set<String> = [
        "Albert", "Bad News", "Bahh", "Bells", "Boing", "Bubbles", "Cellos",
        "Good News", "Jester", "Organ", "Pipe Organ", "Superstar", "Trinoids",
        "Whisper", "Wobble", "Zarvox", "Deranged", "Hysterical", "Junior",
        "Ralph",
    ]

    /// English voices actually installed on this device (novelty ones
    /// excluded). A separately downloaded Enhanced/Premium variant (e.g.
    /// "Daniel (Premium)") gets its own distinct name from the system, so it
    /// simply appears as its own row alongside the standard one. Favorites
    /// sort first, then everything else by name.
    ///
    /// The same name can appear once per region/dialect (e.g. "Eddy" for
    /// both en-US and en-GB) since a region tag isn't part of `.name` — we
    /// only ever keep one row per name, preferring the en-US dialect when
    /// the device has it.
    static func availableVoices() -> [AVSpeechSynthesisVoice] {
        let candidates = AVSpeechSynthesisVoice.speechVoices()
            .filter { $0.language.hasPrefix("en") && !blockedVoiceNames.contains($0.name) }

        let deduped = Dictionary(grouping: candidates, by: \.name).values.compactMap { voices in
            voices.first { $0.language == "en-US" } ?? voices.sorted { $0.language < $1.language }.first
        }

        return deduped.sorted { a, b in
            let aIndex = favoriteOrder.firstIndex(of: a.name)
            let bIndex = favoriteOrder.firstIndex(of: b.name)
            switch (aIndex, bIndex) {
            case let (ai?, bi?): return ai < bi
            case (.some, nil): return true
            case (nil, .some): return false
            case (nil, nil): return a.name < b.name
            }
        }
    }
}
