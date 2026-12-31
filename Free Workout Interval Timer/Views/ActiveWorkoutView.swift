//
//  ActiveWorkoutView.swift
//  Free Workout Interval Timer
//

import SwiftUI
import SwiftData
import StoreKit
import UIKit

struct ActiveWorkoutView: View {
    let blueprint: WorkoutBlueprint
    /// Shown in History. Falls back to "Workout" when the workout is unnamed.
    var workoutName: String = ""
    /// The saved workout this was started from, if any (see `WorkoutSession.planID`).
    var planID: UUID?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.requestReview) private var requestReview
    @AppStorage(AppSettingsKeys.completedWorkoutCount) private var completedWorkoutCount = 0
    @AppStorage(AppSettingsKeys.lastStartedWorkoutID) private var lastStartedWorkoutID = ""
    @AppStorage(AppSettingsKeys.keepScreenAwake) private var keepScreenAwake = true
    @AppStorage(AppSettingsKeys.hapticsEnabled) private var hapticsEnabled = true
    @AppStorage(AppSettingsKeys.warmupDuration) private var warmupDuration = AppSettingsDefaults.warmupDuration
    @AppStorage(AppSettingsKeys.cooldownDuration) private var cooldownDuration = AppSettingsDefaults.cooldownDuration
    @AppStorage(AppSettingsKeys.cueVolume) private var cueVolume = AppSettingsDefaults.cueVolume
    @AppStorage(AppSettingsKeys.voiceAnnouncementsEnabled) private var voiceAnnouncementsEnabled = AppSettingsDefaults.voiceAnnouncementsEnabled
    @AppStorage(AppSettingsKeys.voiceIdentifier) private var voiceIdentifier = AppSettingsDefaults.voiceIdentifier
    @AppStorage(AppSettingsKeys.announceBeforeCountdown) private var announceBeforeCountdown = AppSettingsDefaults.announceBeforeCountdown

    @StateObject private var engine = WorkoutTimerEngine()
    @State private var audio = WorkoutAudioController()
    @State private var voiceAnnouncer = VoiceAnnouncer()
    @State private var glowPulse = false
    @State private var completionMessage = ActiveWorkoutView.completionMessages[0]
    @State private var startedAt = Date.now
    /// Created once the workout has run for `WorkoutSession.minimumRecordedDuration`,
    /// then kept up to date until the screen closes.
    @State private var loggedSession: WorkoutSession?

    /// How often progress is saved while a workout runs, so that a workout
    /// the system ends mid-way (app killed, phone out of battery) is still
    /// logged up to the last save.
    private static let progressSaveInterval: Duration = .seconds(10)

    private static let completionMessages = [
        "Great work today.",
        "Keep it up.",
        "How about another round?",
        "Nothing beats that post-workout feeling.",
        "See you tomorrow?",
        "Your body will thank you later.",
    ]

    var body: some View {
        ZStack {
            Rectangle()
                .fill(mood.background)
                .ignoresSafeArea()

            if engine.runState == .finished {
                completionContent
                ConfettiView()
                    .ignoresSafeArea()
            } else {
                runningContent
            }
        }
        .animation(.easeInOut(duration: 0.5), value: mood)
        .statusBarHidden()
        .task {
            setUp()
        }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(for: Self.progressSaveInterval)
                recordProgress()
            }
        }
        .onDisappear {
            tearDown()
        }
    }

    private var mood: WorkoutMood {
        if engine.runState == .finished { return .celebration }
        return engine.currentSegment?.phase == .work ? .work : .rest
    }

    private var runningContent: some View {
        VStack(spacing: 16) {
            HStack {
                Button {
                    dismiss()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 16, weight: .bold))
                        .foregroundStyle(AppTheme.textPrimary)
                        .frame(width: 40, height: 40)
                        .background(Color.white.opacity(0.08), in: Circle())
                }
                Spacer()
            }

            if let segment = engine.currentSegment {
                VStack(spacing: 6) {
                    Label {
                        Text(segment.title.uppercased())
                            .font(.system(.title3, design: .rounded).weight(.black))
                            .tracking(0.4)
                    } icon: {
                        Image(systemName: segmentIcon(for: segment))
                    }
                    .foregroundStyle(AppTheme.textPrimary)

                    Text(segment.subtitle.uppercased())
                        .font(.system(.caption, design: .rounded).weight(.bold))
                        .tracking(1.2)
                        .foregroundStyle(AppTheme.textSecondary)
                }
            }

            Spacer()

            timerRing
                .frame(width: 260, height: 260)

            Spacer()

            VStack(spacing: 22) {
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        Capsule().fill(Color.white.opacity(0.12))
                        Capsule()
                            .fill(mood.ringGradient)
                            .frame(width: geo.size.width * max(0, min(1, engine.progress)))
                    }
                }
                .frame(height: 5)
                .padding(.horizontal, 40)

                HStack(spacing: 28) {
                    Button {
                        voiceAnnouncer.stop()
                        engine.skipToPreviousSegment()
                    } label: {
                        Image(systemName: "backward.fill")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundStyle(AppTheme.textPrimary)
                            .frame(width: 52, height: 52)
                            .background(Color.white.opacity(0.08), in: Circle())
                    }

                    Button {
                        togglePause()
                    } label: {
                        Image(systemName: engine.runState == .paused ? "play.fill" : "pause.fill")
                            .font(.system(size: 26, weight: .bold))
                            .foregroundStyle(AppTheme.background)
                            .frame(width: 76, height: 76)
                            .background(AppTheme.textPrimary, in: Circle())
                            .shadow(color: mood.glowColor.opacity(0.55), radius: 16)
                    }

                    Button {
                        voiceAnnouncer.stop()
                        engine.skipToNextSegment()
                    } label: {
                        Image(systemName: "forward.fill")
                            .font(.system(size: 20, weight: .bold))
                            .foregroundStyle(AppTheme.textPrimary)
                            .frame(width: 52, height: 52)
                            .background(Color.white.opacity(0.08), in: Circle())
                    }
                }
            }
            .padding(.bottom, 24)
        }
        .padding()
    }

    private var timerRing: some View {
        ZStack {
            Circle()
                .stroke(Color.white.opacity(0.14), lineWidth: 14)

            Circle()
                .trim(from: 0, to: ringProgress)
                .stroke(mood.ringGradient, style: StrokeStyle(lineWidth: 14, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .shadow(color: mood.glowColor.opacity(glowPulse ? 0.85 : 0.45), radius: glowPulse ? 20 : 9)
                .animation(.linear(duration: 0.1), value: ringProgress)

            Text(engine.remainingInSegment.minutesSecondsString)
                .font(.system(size: 64, weight: .black, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(AppTheme.textPrimary)
        }
        .onAppear { startGlowPulse() }
    }

    /// Fraction of the current segment's time still remaining — 1 at the
    /// start of a segment, draining to 0 as it ends.
    private var ringProgress: CGFloat {
        guard let segment = engine.currentSegment, segment.duration > 0 else { return 0 }
        return CGFloat(max(0, min(1, engine.remainingInSegment / segment.duration)))
    }

    private func startGlowPulse() {
        guard !reduceMotion else { return }
        withAnimation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true)) {
            glowPulse = true
        }
    }

    private var completionContent: some View {
        VStack(spacing: 22) {
            ZStack {
                Circle()
                    .fill(AppTheme.flareGradient)
                    .frame(width: 96, height: 96)
                    .shadow(color: AppTheme.flare.opacity(0.55), radius: 22)
                Image(systemName: "checkmark")
                    .font(.system(size: 38, weight: .black))
                    .foregroundStyle(AppTheme.background)
            }

            VStack(spacing: 6) {
                Text("WORKOUT COMPLETE")
                    .font(.system(.title2, design: .rounded).weight(.black))
                    .tracking(1)
                    .foregroundStyle(AppTheme.textPrimary)
                Text(completionMessage)
                    .font(.system(.subheadline, design: .rounded).weight(.semibold))
                    .foregroundStyle(AppTheme.textSecondary)
            }

            Button("Done") {
                dismiss()
            }
            .buttonStyle(GlowButtonStyle(isFullWidth: false, gradient: AppTheme.voltGradient))
            .shadow(color: AppTheme.volt.opacity(0.4), radius: 14, y: 6)
            .padding(.top, 8)
        }
        .padding()
        .task {
            // Ask after the 3rd completed workout (enough for a real
            // opinion to have formed) and again after the 10th, as a second
            // chance to catch someone who ignored or missed the first ask.
            // The system itself also caps how often this can actually
            // appear, but there's no reason to call it beyond these two.
            guard completedWorkoutCount == 3 || completedWorkoutCount == 10 else { return }
            try? await Task.sleep(for: .seconds(1))
            requestReview()
        }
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

        voiceAnnouncer.isEnabled = voiceAnnouncementsEnabled
        voiceAnnouncer.voiceIdentifier = voiceIdentifier

        engine.onLeadUpBeep = { [audio] in
            audio.playLeadUpBeep()
        }
        let beforeCountdown = announceBeforeCountdown
        engine.onAnnounceAhead = { [voiceAnnouncer] current in
            guard let index = segments.firstIndex(of: current),
                  let text = AnnouncementScript.beforeEnd(of: index, in: segments, beforeCountdown: beforeCountdown) else { return }
            voiceAnnouncer.announce(text)
        }
        engine.onSegmentTransition = { [audio, voiceAnnouncer] from, to in
            if let to {
                // Only sound a transition tone between two segments — the
                // very first segment (from == nil) is the workout starting,
                // not a transition, so it stays silent apart from lead-up beeps.
                if from != nil {
                    audio.playTransition(into: to.phase)
                }
                if let index = segments.firstIndex(of: to),
                   let text = AnnouncementScript.onStart(of: index, in: segments, beforeCountdown: beforeCountdown) {
                    voiceAnnouncer.announce(text)
                }
            } else {
                completionMessage = ActiveWorkoutView.completionMessages.randomElement() ?? completionMessage
                audio.playCompletion()
                completedWorkoutCount += 1
                recordProgress(completed: true)
            }
        }

        if keepScreenAwake {
            UIApplication.shared.isIdleTimerDisabled = true
        }

        startedAt = .now
        if let planID {
            lastStartedWorkoutID = planID.uuidString
        }
        engine.start()
    }

    /// Saves how long the workout has run, once that's long enough to count.
    /// Called every few seconds, when the workout finishes, and on exit.
    /// `completed` is only ever passed as true (when the last segment ends);
    /// once a session is marked completed, later saves leave it that way.
    private func recordProgress(completed: Bool = false) {
        let seconds = engine.activeTime
        guard seconds >= WorkoutSession.minimumRecordedDuration else { return }

        if let loggedSession {
            loggedSession.activeSeconds = seconds
            if completed { loggedSession.completed = true }
        } else {
            let name = workoutName.trimmingCharacters(in: .whitespacesAndNewlines)
            let session = WorkoutSession(
                workoutName: name.isEmpty ? "Workout" : name,
                planID: planID,
                startedAt: startedAt,
                activeSeconds: seconds,
                completed: completed
            )
            modelContext.insert(session)
            loggedSession = session
        }
        try? modelContext.save()
    }

    private func tearDown() {
        recordProgress()
        engine.stop()
        audio.endSession()
        voiceAnnouncer.stop()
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
        ),
        workoutName: "Preview Workout"
    )
    .modelContainer(for: WorkoutSession.self, inMemory: true)
}
