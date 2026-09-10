//
//  ToneGenerator.swift
//  Free Workout Interval Timer
//
//  Synthesizes short sine-wave tones on the fly, so the app ships with no
//  bundled sound assets. Each note gets a short fade in/out to avoid clicks.
//

import AVFoundation

enum ToneGenerator {
    struct Note {
        let frequency: Double
        let duration: TimeInterval
    }

    static let sampleRate: Double = 44_100

    /// Renders a sequence of notes, played back to back, into one buffer.
    static func buffer(notes: [Note], amplitude: Double = 0.5) -> AVAudioPCMBuffer {
        let format = AVAudioFormat(standardFormatWithSampleRate: sampleRate, channels: 1)!
        let totalFrames = notes.reduce(0) { $0 + AVAudioFrameCount($1.duration * sampleRate) }
        let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: max(totalFrames, 1))!
        buffer.frameLength = totalFrames

        guard let channel = buffer.floatChannelData?[0] else { return buffer }

        var frameOffset = 0
        for note in notes {
            let noteFrameCount = Int(note.duration * sampleRate)
            let fadeFrameCount = min(noteFrameCount / 4, Int(0.015 * sampleRate))
            for frame in 0..<noteFrameCount {
                let time = Double(frame) / sampleRate
                var sample = sin(2.0 * Double.pi * note.frequency * time) * amplitude

                if frame < fadeFrameCount {
                    sample *= Double(frame) / Double(max(fadeFrameCount, 1))
                } else if frame > noteFrameCount - fadeFrameCount {
                    sample *= Double(noteFrameCount - frame) / Double(max(fadeFrameCount, 1))
                }

                channel[frameOffset + frame] = Float(sample)
            }
            frameOffset += noteFrameCount
        }

        return buffer
    }

    /// A very quiet, near-silent buffer that can be looped to keep the audio
    /// session (and therefore the app) alive in the background between cues.
    static func keepAliveBuffer() -> AVAudioPCMBuffer {
        buffer(notes: [Note(frequency: 20, duration: 1.0)], amplitude: 0.0001)
    }
}
