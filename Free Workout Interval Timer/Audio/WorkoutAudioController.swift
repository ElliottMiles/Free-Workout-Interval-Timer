//
//  WorkoutAudioController.swift
//  Free Workout Interval Timer
//
//  Owns the audio session, the synthesized cue tones, and haptic feedback
//  for an active workout. Configures the session so cues play even with the
//  ringer silenced, mixes with any audio the user already has playing (e.g.
//  music) instead of interrupting it, and keeps a near-silent loop running
//  so the app is eligible to keep firing cues while backgrounded or locked.
//

import AVFoundation
import UIKit

@MainActor
final class WorkoutAudioController {
    private let engine = AVAudioEngine()
    private let cueNode = AVAudioPlayerNode()
    private let keepAliveNode = AVAudioPlayerNode()
    private var isEngineRunning = false

    /// The loudest a cue tone is authored at — corresponds to the user's
    /// volume setting at 100%. Left short of 1.0 for a little clipping headroom.
    private static let maxToneAmplitude = 0.9

    private lazy var leadUpBuffer = ToneGenerator.buffer(
        notes: [ToneGenerator.Note(frequency: 880, duration: 0.12)],
        amplitude: Self.maxToneAmplitude
    )
    private lazy var workToRestBuffer = ToneGenerator.buffer(
        notes: [
            ToneGenerator.Note(frequency: 700, duration: 0.16),
            ToneGenerator.Note(frequency: 420, duration: 0.24),
        ],
        amplitude: Self.maxToneAmplitude
    )
    private lazy var restToWorkBuffer = ToneGenerator.buffer(
        notes: [
            ToneGenerator.Note(frequency: 500, duration: 0.14),
            ToneGenerator.Note(frequency: 900, duration: 0.2),
        ],
        amplitude: Self.maxToneAmplitude
    )
    private lazy var completionBuffer = ToneGenerator.buffer(
        notes: [
            ToneGenerator.Note(frequency: 523.25, duration: 0.15),
            ToneGenerator.Note(frequency: 659.25, duration: 0.15),
            ToneGenerator.Note(frequency: 783.99, duration: 0.35),
        ],
        amplitude: Self.maxToneAmplitude
    )
    private lazy var keepAliveLoopBuffer = ToneGenerator.keepAliveBuffer()

    private let lightImpact = UIImpactFeedbackGenerator(style: .light)
    private let heavyImpact = UIImpactFeedbackGenerator(style: .heavy)

    var hapticsEnabled = true

    /// Cue volume as a 0...1 fraction of `maxToneAmplitude`. Also scales the
    /// (already near-silent) keep-alive loop, which is harmless.
    var volume: Float = 1 {
        didSet { engine.mainMixerNode.outputVolume = volume }
    }

    init() {
        engine.attach(cueNode)
        engine.attach(keepAliveNode)
        let format = leadUpBuffer.format
        engine.connect(cueNode, to: engine.mainMixerNode, format: format)
        engine.connect(keepAliveNode, to: engine.mainMixerNode, format: format)
        engine.mainMixerNode.outputVolume = volume
    }

    /// Call once when a workout session begins.
    func prepareSession() {
        do {
            let session = AVAudioSession.sharedInstance()
            try session.setCategory(.playback, mode: .default, options: [.mixWithOthers])
            try session.setActive(true)
        } catch {
            print("WorkoutAudioController: failed to activate audio session — \(error)")
        }

        startEngineIfNeeded()
        keepAliveNode.scheduleBuffer(keepAliveLoopBuffer, at: nil, options: .loops)
        keepAliveNode.play()

        lightImpact.prepare()
        heavyImpact.prepare()
    }

    /// Call once when a workout session ends (finished or stopped early).
    func endSession() {
        keepAliveNode.stop()
        cueNode.stop()
        engine.stop()
        isEngineRunning = false
        try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
    }

    func playLeadUpBeep() {
        play(leadUpBuffer)
        if hapticsEnabled { lightImpact.impactOccurred() }
    }

    func playTransition(into phase: SegmentPhase) {
        play(phase == .work ? restToWorkBuffer : workToRestBuffer)
        if hapticsEnabled { heavyImpact.impactOccurred() }
    }

    func playCompletion() {
        play(completionBuffer)
        guard hapticsEnabled else { return }

        // Three quick taps instead of one, to feel distinct from the
        // single-tap transition haptic.
        heavyImpact.impactOccurred()
        Task { @MainActor [heavyImpact] in
            try? await Task.sleep(nanoseconds: 140_000_000)
            heavyImpact.impactOccurred()
            try? await Task.sleep(nanoseconds: 140_000_000)
            heavyImpact.impactOccurred()
        }
    }

    private func startEngineIfNeeded() {
        guard !isEngineRunning else { return }
        do {
            try engine.start()
            isEngineRunning = true
        } catch {
            print("WorkoutAudioController: failed to start audio engine — \(error)")
        }
    }

    private func play(_ buffer: AVAudioPCMBuffer) {
        startEngineIfNeeded()
        cueNode.stop()
        cueNode.scheduleBuffer(buffer, at: nil)
        cueNode.play()
    }
}
