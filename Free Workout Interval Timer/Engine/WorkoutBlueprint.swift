//
//  WorkoutBlueprint.swift
//  Free Workout Interval Timer
//
//  Pure, platform-agnostic description of a workout and the timed segments it
//  expands into. Deliberately has no dependency on SwiftUI, SwiftData, or
//  AVFoundation so it can be reused as-is (e.g. by a future watchOS target).
//

import Foundation

/// A workout's raw parameters. Each round carries its own ordered list of
/// exercise names, so a future version can give rounds independent circuits
/// without changing this type — v1's UI just happens to fill every round
/// with the same names.
struct WorkoutBlueprint: Identifiable {
    let id = UUID()
    var rounds: [[String]]
    var workDuration: TimeInterval
    var restBetweenSetsDuration: TimeInterval
    var restBetweenRoundsDuration: TimeInterval
    /// When set, each round plays this exact, explicitly-timed sequence
    /// instead of the uniform grid built from `rounds`/`workDuration`/
    /// `restBetweenSetsDuration` (which are ignored). `restBetweenRounds
    /// Duration` still applies between repeats of it.
    var customIntervals: [CustomInterval]?
    var customRoundCount: Int = 1

    var roundCount: Int { customIntervals != nil ? customRoundCount : rounds.count }
}

enum CustomIntervalKind: String, Codable, Equatable {
    case work
    case rest
}

/// One user-defined entry in a Custom Intervals workout: an explicitly timed
/// work interval (with its own name) or rest interval, played back exactly
/// as entered rather than expanded from a uniform duration.
struct CustomInterval: Identifiable, Equatable {
    let id = UUID()
    var kind: CustomIntervalKind
    var name: String
    var duration: TimeInterval
}

enum SegmentPhase: Equatable {
    case work
    case rest
}

/// One timed block of a running workout (a work set or a rest period).
struct WorkoutSegment: Identifiable, Equatable {
    let id = UUID()
    let phase: SegmentPhase
    /// Large headline text, e.g. the exercise name, "Rest", or "Cooldown".
    let title: String
    /// Small supporting text, e.g. "Round 2 of 4 · Set 3 of 5".
    let subtitle: String
    let duration: TimeInterval
    let roundIndex: Int
    let isFinalSegment: Bool
    /// True only for the warmup countdown played before the first work set.
    var isWarmup: Bool = false
    /// True only for the cooldown period played after the last round.
    var isCooldown: Bool = false
}

enum WorkoutBuilder {
    /// Expands a blueprint into the ordered sequence of segments a workout
    /// session will run through: an optional "Get Ready" warmup countdown
    /// before the first work set, the rounds themselves (with rest between
    /// rounds, but never trailing after the last one), and an optional
    /// cooldown period at the very end. Either is skipped when its duration
    /// is 0.
    static func segments(for blueprint: WorkoutBlueprint, warmupDuration: TimeInterval, cooldownDuration: TimeInterval) -> [WorkoutSegment] {
        var result: [WorkoutSegment] = []
        let roundCount = blueprint.roundCount

        let firstExerciseName = blueprint.customIntervals?.first(where: { $0.kind == .work })?.name ?? blueprint.rounds.first?.first

        if warmupDuration > 0, let firstExerciseName {
            result.append(
                WorkoutSegment(
                    phase: .rest,
                    title: "Get Ready",
                    subtitle: "First: \(firstExerciseName)",
                    duration: warmupDuration,
                    roundIndex: 0,
                    isFinalSegment: false,
                    isWarmup: true
                )
            )
        }

        for roundIndex in 0..<roundCount {
            let isLastRound = roundIndex == roundCount - 1

            if let customIntervals = blueprint.customIntervals {
                for interval in customIntervals {
                    result.append(
                        WorkoutSegment(
                            phase: interval.kind == .work ? .work : .rest,
                            title: interval.kind == .work ? interval.name : "Rest",
                            subtitle: "Round \(roundIndex + 1) of \(roundCount)",
                            duration: interval.duration,
                            roundIndex: roundIndex,
                            isFinalSegment: false
                        )
                    )
                }
            } else {
                let setNames = blueprint.rounds[roundIndex]
                let setCount = setNames.count

                for (setIndex, exerciseName) in setNames.enumerated() {
                    let isLastSetInRound = setIndex == setCount - 1
                    result.append(
                        WorkoutSegment(
                            phase: .work,
                            title: exerciseName,
                            subtitle: "Round \(roundIndex + 1) of \(roundCount) · Set \(setIndex + 1) of \(setCount)",
                            duration: blueprint.workDuration,
                            roundIndex: roundIndex,
                            isFinalSegment: false
                        )
                    )

                    if !isLastSetInRound, blueprint.restBetweenSetsDuration > 0 {
                        let nextName = setNames[setIndex + 1]
                        result.append(
                            WorkoutSegment(
                                phase: .rest,
                                title: "Rest",
                                subtitle: "Next: \(nextName)",
                                duration: blueprint.restBetweenSetsDuration,
                                roundIndex: roundIndex,
                                isFinalSegment: false
                            )
                        )
                    }
                }
            }

            if !isLastRound, blueprint.restBetweenRoundsDuration > 0 {
                result.append(
                    WorkoutSegment(
                        phase: .rest,
                        title: "Rest",
                        subtitle: "Next: Round \(roundIndex + 2) of \(roundCount)",
                        duration: blueprint.restBetweenRoundsDuration,
                        roundIndex: roundIndex,
                        isFinalSegment: false
                    )
                )
            }
        }

        if cooldownDuration > 0 {
            result.append(
                WorkoutSegment(
                    phase: .rest,
                    title: "Cooldown",
                    subtitle: "Workout complete",
                    duration: cooldownDuration,
                    roundIndex: roundCount - 1,
                    isFinalSegment: false,
                    isCooldown: true
                )
            )
        }

        // Mark whichever segment is actually last, in case there's no
        // trailing cooldown segment (duration == 0).
        if let lastIndex = result.indices.last, !result[lastIndex].isFinalSegment {
            var last = result[lastIndex]
            last = WorkoutSegment(
                phase: last.phase,
                title: last.title,
                subtitle: last.subtitle,
                duration: last.duration,
                roundIndex: last.roundIndex,
                isFinalSegment: true,
                isWarmup: last.isWarmup,
                isCooldown: last.isCooldown
            )
            result[lastIndex] = last
        }

        return result
    }

    static func totalDuration(for blueprint: WorkoutBlueprint, warmupDuration: TimeInterval, cooldownDuration: TimeInterval) -> TimeInterval {
        segments(for: blueprint, warmupDuration: warmupDuration, cooldownDuration: cooldownDuration).reduce(0) { $0 + $1.duration }
    }
}
