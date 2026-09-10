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

    @Published private(set) var runState: RunState = .idle
    @Published private(set) var currentIndex: Int = 0
    @Published private(set) var remainingInSegment: TimeInterval = 0

    private(set) var segments: [WorkoutSegment] = []

    private var segmentEndDate: Date?
    private var remainingAtPause: TimeInterval?
    private var firedLeadUpThresholds: Set<Int> = []
    private var timer: DispatchSourceTimer?

    /// Fired for each of the 3 lead-up beeps before a segment ends.
    var onLeadUpBeep: (() -> Void)?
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
    }

    func start() {
        guard runState == .idle, let first = segments.first else { return }
        runState = .running
        beginSegment(first)
        onSegmentTransition?(nil, first)
    }

    func pause() {
        guard runState == .running else { return }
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
        startTimer()
    }

    func stop() {
        stopTimer()
        runState = .idle
        currentIndex = 0
        segmentEndDate = nil
        remainingAtPause = nil
        remainingInSegment = segments.first?.duration ?? 0
    }

    private func beginSegment(_ segment: WorkoutSegment) {
        firedLeadUpThresholds = []
        remainingInSegment = segment.duration
        segmentEndDate = Date().addingTimeInterval(segment.duration)
        startTimer()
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

    private func advance() {
        let finishedSegment = currentSegment
        let nextIndex = currentIndex + 1

        guard segments.indices.contains(nextIndex) else {
            stopTimer()
            runState = .finished
            currentIndex = segments.count
            remainingInSegment = 0
            segmentEndDate = nil
            onSegmentTransition?(finishedSegment, nil)
            return
        }

        currentIndex = nextIndex
        let next = segments[nextIndex]
        beginSegment(next)
        onSegmentTransition?(finishedSegment, next)
    }
}
