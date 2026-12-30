//
//  WorkoutTimerEngine.swift
//  Free Workout Interval Timer
//
//  Drives a loaded sequence of WorkoutSegments against the wall clock, so
//  the displayed countdown stays correct even if ticks are delayed (e.g. the
//  app briefly loses CPU time in the background). Notifies a controller of
//  lead-up beeps, segment transitions, and completion via closures — it has
//  no knowledge of audio, haptics, or SwiftUI.
//

import Combine
import Foundation

@MainActor
final class WorkoutTimerEngine: ObservableObject {
    enum RunState: Equatable {
        case idle
        case running
        case paused
        case finished
    }

    /// Seconds-remaining thresholds at which a lead-up beep should fire.
    private static let leadUpThresholds: [Int] = [3, 2, 1]
    /// Seconds remaining at which to announce what's coming next. Leaves room
    /// for the words to finish before the first lead-up beep. A segment
    /// shorter than this fires it as soon as it starts.
    private static let announceAheadThreshold: TimeInterval = 5
    /// How far into a segment the user can be before the rewind button
    /// restarts it instead of jumping to the previous segment.
    private static let rewindThreshold: TimeInterval = 3

    @Published private(set) var runState: RunState = .idle
    @Published private(set) var currentIndex: Int = 0
    @Published private(set) var remainingInSegment: TimeInterval = 0

    private(set) var segments: [WorkoutSegment] = []

    private var segmentEndDate: Date?
    private var remainingAtPause: TimeInterval?
    private var firedLeadUpThresholds: Set<Int> = []
    private var hasFiredAnnounceAhead = false
    private var timer: DispatchSourceTimer?

    /// Time spent in the running state so far, across pauses. Wall-clock, so
    /// skipping ahead never adds the skipped time and pausing never counts.
    private var accumulatedActiveTime: TimeInterval = 0
    private var activeSince: Date?

    /// How long the workout has actually been running (not paused).
    var activeTime: TimeInterval {
        accumulatedActiveTime + (activeSince.map { Date().timeIntervalSince($0) } ?? 0)
    }

    /// Fired for each of the 3 lead-up beeps before a segment ends.
    var onLeadUpBeep: (() -> Void)?
    /// Fired once per segment, `announceAheadThreshold` seconds before it ends.
    var onAnnounceAhead: ((_ current: WorkoutSegment) -> Void)?
    /// Fired the instant a segment ends and the next one begins (or the
    /// workout finishes, in which case `to` is nil).
    var onSegmentTransition: ((_ from: WorkoutSegment?, _ to: WorkoutSegment?) -> Void)?

    var currentSegment: WorkoutSegment? {
        segments.indices.contains(currentIndex) ? segments[currentIndex] : nil
    }

    var progress: Double {
        guard !segments.isEmpty else { return 0 }
        return Double(currentIndex) / Double(segments.count)
    }

    func load(_ segments: [WorkoutSegment]) {
        stopTimer()
        self.segments = segments
        currentIndex = 0
        runState = .idle
        remainingInSegment = segments.first?.duration ?? 0
        segmentEndDate = nil
        remainingAtPause = nil
        firedLeadUpThresholds = []
        hasFiredAnnounceAhead = false
        accumulatedActiveTime = 0
        activeSince = nil
    }

    func start() {
        guard runState == .idle, let first = segments.first else { return }
        runState = .running
        activeSince = Date()
        beginSegment(first)
        onSegmentTransition?(nil, first)
    }

    func pause() {
        guard runState == .running else { return }
        endActiveStretch()
        remainingAtPause = remainingInSegment
        segmentEndDate = nil
        runState = .paused
        stopTimer()
    }

    func resume() {
        guard runState == .paused, let remaining = remainingAtPause else { return }
        segmentEndDate = Date().addingTimeInterval(remaining)
        remainingAtPause = nil
        runState = .running
        activeSince = Date()
        startTimer()
    }

    /// Folds the stretch that's been running since the last start/resume into
    /// `accumulatedActiveTime`.
    private func endActiveStretch() {
        guard let since = activeSince else { return }
        accumulatedActiveTime += Date().timeIntervalSince(since)
        activeSince = nil
    }

    func stop() {
        endActiveStretch()
        stopTimer()
        runState = .idle
        currentIndex = 0
        segmentEndDate = nil
        remainingAtPause = nil
        remainingInSegment = segments.first?.duration ?? 0
    }

    private func beginSegment(_ segment: WorkoutSegment, paused: Bool = false) {
        firedLeadUpThresholds = []
        hasFiredAnnounceAhead = false
        remainingInSegment = segment.duration
        if paused {
            segmentEndDate = nil
            remainingAtPause = segment.duration
            stopTimer()
        } else {
            segmentEndDate = Date().addingTimeInterval(segment.duration)
            startTimer()
        }
    }

    /// Jumps directly to the segment at `index`, firing the same transition
    /// callback a natural advance would (so the transition tone and voice
    /// announcement stay consistent with manual skip/rewind).
    private func goToSegment(at index: Int, preservePause: Bool) {
        guard segments.indices.contains(index) else { return }
        let previousSegment = currentSegment
        currentIndex = index
        let target = segments[index]
        beginSegment(target, paused: preservePause)
        onSegmentTransition?(previousSegment, target)
    }

    /// Skips to the next segment, or finishes the workout if this is the
    /// last one. Mirrors the tick-driven `advance()` but preserves a paused
    /// state instead of always resuming.
    func skipToNextSegment() {
        guard runState == .running || runState == .paused else { return }
        advance(preservePause: runState == .paused)
    }

    /// Restarts the current segment, unless the user is within
    /// `rewindThreshold` seconds of its start, in which case it jumps to the
    /// start of the previous segment instead (or restarts the current one
    /// if there is no previous segment).
    func skipToPreviousSegment() {
        guard runState == .running || runState == .paused, let current = currentSegment else { return }
        let elapsed = current.duration - remainingInSegment
        let targetIndex = (elapsed > Self.rewindThreshold || currentIndex == 0) ? currentIndex : currentIndex - 1
        goToSegment(at: targetIndex, preservePause: runState == .paused)
    }

    private func startTimer() {
        stopTimer()
        let source = DispatchSource.makeTimerSource(queue: .main)
        source.schedule(deadline: .now(), repeating: 0.1)
        source.setEventHandler { [weak self] in
            self?.tick()
        }
        source.resume()
        timer = source
    }

    private func stopTimer() {
        timer?.cancel()
        timer = nil
    }

    private func tick() {
        guard let endDate = segmentEndDate, let segment = currentSegment else { return }
        let remaining = endDate.timeIntervalSinceNow
        remainingInSegment = max(0, remaining)

        if !hasFiredAnnounceAhead, remaining > 0, remaining <= Self.announceAheadThreshold {
            hasFiredAnnounceAhead = true
            onAnnounceAhead?(segment)
        }

        for threshold in Self.leadUpThresholds {
            if remaining <= Double(threshold),
               !firedLeadUpThresholds.contains(threshold),
               segment.duration > Double(threshold) {
                firedLeadUpThresholds.insert(threshold)
                onLeadUpBeep?()
            }
        }

        if remaining <= 0 {
            advance()
        }
    }

    private func advance(preservePause: Bool = false) {
        let finishedSegment = currentSegment
        let nextIndex = currentIndex + 1

        guard segments.indices.contains(nextIndex) else {
            endActiveStretch()
            stopTimer()
            runState = .finished
            currentIndex = segments.count
            remainingInSegment = 0
            segmentEndDate = nil
            remainingAtPause = nil
            onSegmentTransition?(finishedSegment, nil)
            return
        }

        currentIndex = nextIndex
        let next = segments[nextIndex]
        beginSegment(next, paused: preservePause)
        onSegmentTransition?(finishedSegment, next)
    }
}
