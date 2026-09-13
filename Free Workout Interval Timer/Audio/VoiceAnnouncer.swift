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
    /// excluded), preferring the highest-quality variant of each name — a
    /// user who has downloaded the Enhanced or Premium version of a voice in
    /// Settings -> Accessibility -> Spoken Content -> Voices gets that one
    /// automatically. Favorites sort first, then everything else by name.
    static func availableVoices() -> [AVSpeechSynthesisVoice] {
        let candidates = AVSpeechSynthesisVoice.speechVoices()
            .filter { $0.language.hasPrefix("en") && !blockedVoiceNames.contains($0.name) }

        var bestByName: [String: AVSpeechSynthesisVoice] = [:]
        for voice in candidates {
            if let existing = bestByName[voice.name], existing.quality.rank >= voice.quality.rank {
                continue
            }
            bestByName[voice.name] = voice
        }

        return bestByName.values.sorted { a, b in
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

private extension AVSpeechSynthesisVoiceQuality {
    /// Higher is better; lets us pick the best installed variant of a voice.
    var rank: Int {
        switch self {
        case .premium: return 2
        case .enhanced: return 1
        default: return 0
        }
    }
}
