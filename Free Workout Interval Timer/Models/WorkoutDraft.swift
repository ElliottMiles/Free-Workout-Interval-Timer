//
//  WorkoutDraft.swift
//  Free Workout Interval Timer
//
//  An in-memory, editable representation of a workout's setup form. Kept
//  separate from the SwiftData model so the form can bind to plain value
//  types and only commit to the store on Save.
//

import Foundation

struct WorkoutDraft: Equatable {
    var name: String = ""
    var numberOfRounds: Int = 3
    var numberOfSets: Int = 4
    var workDuration: TimeInterval = 30
    var restBetweenSets: TimeInterval = 15
    var restBetweenRounds: TimeInterval = 60
    var exerciseNames: [String] = ["", "", "", ""]
    /// Scheduled reminders, keyed by `Weekday.rawValue`.
    var reminders: [Int: ReminderTime] = [:]

    static let roundsRange = 1...50
    static let setsRange = 1...50

    /// Keeps `exerciseNames` in sync with `numberOfSets`, preserving
    /// existing entries where possible.
    mutating func syncExerciseNamesCount() {
        if exerciseNames.count < numberOfSets {
            exerciseNames.append(contentsOf: Array(repeating: "", count: numberOfSets - exerciseNames.count))
        } else if exerciseNames.count > numberOfSets {
            exerciseNames.removeLast(exerciseNames.count - numberOfSets)
        }
    }

    /// Removes the exercise at `index` and drops `numberOfSets` to match.
    /// No-ops if only one exercise remains, since a workout needs at least one.
    mutating func deleteExercise(at index: Int) {
        guard exerciseNames.count > 1, exerciseNames.indices.contains(index) else { return }
        exerciseNames.remove(at: index)
        numberOfSets = exerciseNames.count
    }

    /// Exercise names with blanks replaced by a positional default label.
    var normalizedExerciseNames: [String] {
        exerciseNames.enumerated().map { index, name in
            let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
            return trimmed.isEmpty ? "Set \(index + 1)" : trimmed
        }
    }

    var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var isValidForStart: Bool {
        numberOfRounds > 0 && numberOfSets > 0 && workDuration > 0
    }

    var isValidForSave: Bool {
        isValidForStart && !trimmedName.isEmpty
    }

    var blueprint: WorkoutBlueprint {
        let names = normalizedExerciseNames
        let rounds = Array(repeating: names, count: numberOfRounds)
        return WorkoutBlueprint(
            rounds: rounds,
            workDuration: workDuration,
            restBetweenSetsDuration: restBetweenSets,
            restBetweenRoundsDuration: restBetweenRounds
        )
    }

    func totalDuration(warmupDuration: TimeInterval, cooldownDuration: TimeInterval) -> TimeInterval {
        WorkoutBuilder.totalDuration(for: blueprint, warmupDuration: warmupDuration, cooldownDuration: cooldownDuration)
    }
}

extension WorkoutDraft {
    init(plan: WorkoutPlan) {
        name = plan.name
        let rounds = plan.orderedRounds
        numberOfRounds = max(rounds.count, 1)
        let firstRoundSets = rounds.first?.orderedSets ?? []
        numberOfSets = max(firstRoundSets.count, 1)
        workDuration = plan.workDuration
        restBetweenSets = plan.restBetweenSetsDuration
        restBetweenRounds = plan.restBetweenRoundsDuration
        exerciseNames = firstRoundSets.map(\.exerciseName)
        syncExerciseNamesCount()
        reminders = Dictionary(uniqueKeysWithValues: plan.reminders.map {
            ($0.weekday, ReminderTime(hour: $0.hour, minute: $0.minute))
        })
    }
}
