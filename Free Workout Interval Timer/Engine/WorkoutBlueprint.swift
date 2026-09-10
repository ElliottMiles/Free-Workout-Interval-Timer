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

    var roundCount: Int { rounds.count }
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
}

enum WorkoutBuilder {
    /// Expands a blueprint into the ordered sequence of segments a workout
    /// session will run through, starting with a "Get Ready" warmup countdown
    /// (skipped if `warmupDuration` is 0) and including the closing
    /// rest-between-rounds segment (labeled as a cooldown) after the final
    /// round.
    static func segments(for blueprint: WorkoutBlueprint, warmupDuration: TimeInterval) -> [WorkoutSegment] {
        var result: [WorkoutSegment] = []
        let roundCount = blueprint.roundCount

        if warmupDuration > 0, let firstExercise = blueprint.rounds.first?.first {
            result.append(
                WorkoutSegment(
                    phase: .rest,
                    title: "Get Ready",
                    subtitle: "First: \(firstExercise)",
                    duration: warmupDuration,
                    roundIndex: 0,
                    isFinalSegment: false,
                    isWarmup: true
                )
            )
        }

        for (roundIndex, setNames) in blueprint.rounds.enumerated() {
            let setCount = setNames.count
            let isLastRound = roundIndex == roundCount - 1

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

            if blueprint.restBetweenRoundsDuration > 0 {
                let subtitle = isLastRound ? "Workout complete" : "Next: Round \(roundIndex + 2) of \(roundCount)"
                result.append(
                    WorkoutSegment(
                        phase: .rest,
                        title: isLastRound ? "Cooldown" : "Rest",
                        subtitle: subtitle,
                        duration: blueprint.restBetweenRoundsDuration,
                        roundIndex: roundIndex,
                        isFinalSegment: isLastRound
                    )
                )
            }
        }

        // Mark whichever segment is actually last, in case there's no
        // trailing rest-between-rounds segment (duration == 0).
        if let lastIndex = result.indices.last, !result[lastIndex].isFinalSegment {
            let last = result[lastIndex]
            result[lastIndex] = WorkoutSegment(
                phase: last.phase,
                title: last.title,
                subtitle: last.subtitle,
                duration: last.duration,
                roundIndex: last.roundIndex,
                isFinalSegment: true
            )
        }

        return result
    }

    static func totalDuration(for blueprint: WorkoutBlueprint, warmupDuration: TimeInterval) -> TimeInterval {
        segments(for: blueprint, warmupDuration: warmupDuration).reduce(0) { $0 + $1.duration }
    }
}
