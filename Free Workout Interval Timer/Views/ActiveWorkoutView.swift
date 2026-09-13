//
//  ActiveWorkoutView.swift
//  Free Workout Interval Timer
//

import SwiftUI
import UIKit

struct ActiveWorkoutView: View {
    let blueprint: WorkoutBlueprint

    @Environment(\.dismiss) private var dismiss
    @AppStorage(AppSettingsKeys.keepScreenAwake) private var keepScreenAwake = true
    @AppStorage(AppSettingsKeys.hapticsEnabled) private var hapticsEnabled = true
    @AppStorage(AppSettingsKeys.warmupDuration) private var warmupDuration = AppSettingsDefaults.warmupDuration
    @AppStorage(AppSettingsKeys.cooldownDuration) private var cooldownDuration = AppSettingsDefaults.cooldownDuration
    @AppStorage(AppSettingsKeys.cueVolume) private var cueVolume = AppSettingsDefaults.cueVolume

    @StateObject private var engine = WorkoutTimerEngine()
    @State private var audio = WorkoutAudioController()

    var body: some View {
        ZStack {
            backgroundColor.ignoresSafeArea()

            if engine.runState == .finished {
                completionContent
            } else {
                runningContent
            }
        }
        .animation(.easeInOut(duration: 0.4), value: backgroundColorKey)
        .statusBarHidden()
        .task {
            setUp()
        }
        .onDisappear {
            tearDown()
        }
    }

    private var runningContent: some View {
        VStack(spacing: 16) {
            HStack {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.title2.weight(.semibold))
                        .foregroundStyle(.white)
                        .frame(width: 44, height: 44)
                }
                Spacer()
            }

            if let segment = engine.currentSegment {
                VStack(spacing: 4) {
                    Label(segment.title, systemImage: segmentIcon(for: segment))
                        .font(.system(size: 26, weight: .bold, design: .rounded))
                        .foregroundStyle(.white)

                    Text(segment.subtitle)
                        .font(.headline)
                        .foregroundStyle(.white.opacity(0.8))
                }
            }

            Spacer()

            timerRing
                .frame(width: 260, height: 260)

            Spacer()

            VStack(spacing: 20) {
                ProgressView(value: engine.progress)
                    .tint(.white)
                    .padding(.horizontal, 32)

                Button {
                    togglePause()
                } label: {
                    Image(systemName: engine.runState == .paused ? "play.fill" : "pause.fill")
                        .font(.system(size: 30))
                        .foregroundStyle(backgroundColor)
                        .frame(width: 84, height: 84)
                        .background(.white)
                        .clipShape(Circle())
                }
            }
            .padding(.bottom, 24)
        }
        .padding()
    }

    private var timerRing: some View {
        ZStack {
            Circle()
                .stroke(Color.white.opacity(0.25), lineWidth: 14)

            Circle()
                .trim(from: 0, to: ringProgress)
                .stroke(Color.white, style: StrokeStyle(lineWidth: 14, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .animation(.linear(duration: 0.1), value: ringProgress)

            Text(engine.remainingInSegment.minutesSecondsString)
                .font(.system(size: 64, weight: .heavy, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.white)
        }
    }

    /// Fraction of the current segment's time still remaining — 1 at the
    /// start of a segment, draining to 0 as it ends.
    private var ringProgress: CGFloat {
        guard let segment = engine.currentSegment, segment.duration > 0 else { return 0 }
        return CGFloat(max(0, min(1, engine.remainingInSegment / segment.duration)))
    }

    private var completionContent: some View {
        VStack(spacing: 20) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 72))
                .foregroundStyle(.white)

            Text("Workout Complete")
                .font(.largeTitle.bold())
                .foregroundStyle(.white)

            Button("Done") {
                dismiss()
            }
            .buttonStyle(.borderedProminent)
            .tint(.white)
            .foregroundStyle(backgroundColor)
            .controlSize(.large)
            .padding(.top, 12)
        }
        .padding()
    }

    private var backgroundColor: Color {
        if engine.runState == .finished {
            return Color(red: 0.16, green: 0.58, blue: 0.42)
        }
        switch engine.currentSegment?.phase {
        case .work:
            return Color(red: 0.92, green: 0.33, blue: 0.18)
        case .rest, .none:
            return Color(red: 0.13, green: 0.46, blue: 0.58)
        }
    }

    /// A cheap Equatable proxy for `backgroundColor`, so `.animation(value:)`
    /// only re-triggers when the phase actually changes.
    private var backgroundColorKey: Int {
        if engine.runState == .finished { return 2 }
        return engine.currentSegment?.phase == .work ? 0 : 1
    }

    private func segmentIcon(for segment: WorkoutSegment) -> String {
        if segment.isWarmup { return "hourglass" }
        if segment.isCooldown { return "figure.cooldown" }
        return segment.phase == .work ? "flame.fill" : "wind"
    }

    private func setUp() {
        let segments = WorkoutBuilder.segments(for: blueprint, warmupDuration: warmupDuration, cooldownDuration: cooldownDuration)
        engine.load(segments)

        audio.hapticsEnabled = hapticsEnabled
        audio.volume = Float(cueVolume)
        audio.prepareSession()

        engine.onLeadUpBeep = { [audio] in
            audio.playLeadUpBeep()
        }
        engine.onSegmentTransition = { [audio] from, to in
            if let to {
                // Only sound a transition tone between two segments — the
                // very first segment (from == nil) is the workout starting,
                // not a transition, so it stays silent apart from lead-up beeps.
                if from != nil {
                    audio.playTransition(into: to.phase)
                }
            } else {
                audio.playCompletion()
            }
        }

        if keepScreenAwake {
            UIApplication.shared.isIdleTimerDisabled = true
        }

        engine.start()
    }

    private func tearDown() {
        engine.stop()
        audio.endSession()
        UIApplication.shared.isIdleTimerDisabled = false
    }

    private func togglePause() {
        switch engine.runState {
        case .running:
            engine.pause()
        case .paused:
            engine.resume()
        default:
            break
        }
    }
}

#Preview {
    ActiveWorkoutView(
        blueprint: WorkoutBlueprint(
            rounds: Array(repeating: ["Push-ups", "Squats", "Plank"], count: 2),
            workDuration: 20,
            restBetweenSetsDuration: 10,
            restBetweenRoundsDuration: 30
        )
    )
}
