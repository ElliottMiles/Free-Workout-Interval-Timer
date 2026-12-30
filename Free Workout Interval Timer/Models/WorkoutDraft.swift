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
    /// The icon picked by hand; nil means automatic (see `WorkoutIcon`).
    var iconName: String?
    var numberOfRounds: Int = 3
    var numberOfSets: Int = 4
    var workDuration: TimeInterval = 30
    var restBetweenSets: TimeInterval = 15
    var restBetweenRounds: TimeInterval = 60
    var exerciseNames: [String] = ["", "", "", ""]
    /// Scheduled reminders, keyed by `Weekday.rawValue`.
    var reminders: [Int: ReminderTime] = [:]

    /// Which configuration is currently active. Structured
    /// (numberOfRounds/numberOfSets/workDuration/restBetweenSets/
    /// restBetweenRounds/exerciseNames above) and Custom Intervals
    /// (customNumberOfRounds/customRestBetweenRounds/customIntervals below)
    /// are two fully independent configurations — switching between them
    /// never changes the other's values. The only exception is the first
    /// time Custom Intervals is turned on for a workout that's never used
    /// it before, which seeds it from whatever Structured currently has.
    var usesCustomIntervals: Bool = false
    var customNumberOfRounds: Int = 1
    var customRestBetweenRounds: TimeInterval = 60
    var customIntervals: [CustomInterval] = []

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

    var canAddExercise: Bool { numberOfSets < Self.setsRange.upperBound }

    /// Adds a blank exercise at the end and raises `numberOfSets` to match.
    mutating func addExercise() {
        guard canAddExercise else { return }
        numberOfSets += 1
        syncExerciseNamesCount()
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

    /// Custom intervals with blank work names replaced by a positional
    /// default label. Rest intervals have no name to normalize.
    var normalizedCustomIntervals: [CustomInterval] {
        customIntervals.enumerated().map { index, interval in
            guard interval.kind == .work else { return interval }
            var normalized = interval
            let trimmed = interval.name.trimmingCharacters(in: .whitespacesAndNewlines)
            normalized.name = trimmed.isEmpty ? "Interval \(index + 1)" : trimmed
            return normalized
        }
    }

    /// Copies the current Structured configuration into the Custom
    /// Intervals one (one work interval per exercise, plus an explicit rest
    /// interval wherever `restBetweenSets` would've inserted one), so
    /// turning on Custom Intervals for the first time doesn't start from a
    /// blank list. No-ops if a custom list already exists — this is a
    /// one-time seed, not an ongoing sync.
    mutating func seedCustomIntervalsFromSimpleStructureIfNeeded() {
        guard customIntervals.isEmpty else { return }
        importCustomIntervalsFromStructure()
    }

    /// Replaces the whole Custom Intervals configuration (rounds, rest
    /// between rounds and the interval list) with a copy of the current
    /// Structured one. Used by the explicit "Import from Structured" button.
    mutating func importCustomIntervalsFromStructure() {
        customNumberOfRounds = numberOfRounds
        customRestBetweenRounds = restBetweenRounds

        var seeded: [CustomInterval] = []
        let names = normalizedExerciseNames
        for (index, name) in names.enumerated() {
            seeded.append(CustomInterval(kind: .work, name: name, duration: workDuration))
            if index < names.count - 1, restBetweenSets > 0 {
                seeded.append(CustomInterval(kind: .rest, name: "", duration: restBetweenSets))
            }
        }
        customIntervals = seeded.isEmpty ? [CustomInterval(kind: .work, name: "", duration: 30)] : seeded
    }

    var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var isValidForStart: Bool {
        if usesCustomIntervals {
            return customNumberOfRounds > 0 && !customIntervals.isEmpty && customIntervals.allSatisfy { $0.duration > 0 }
        }
        return numberOfRounds > 0 && numberOfSets > 0 && workDuration > 0
    }

    var isValidForSave: Bool {
        isValidForStart && !trimmedName.isEmpty
    }

    var blueprint: WorkoutBlueprint {
        if usesCustomIntervals {
            return WorkoutBlueprint(
                rounds: [],
                workDuration: workDuration,
                restBetweenSetsDuration: restBetweenSets,
                restBetweenRoundsDuration: customRestBetweenRounds,
                customIntervals: normalizedCustomIntervals,
                customRoundCount: customNumberOfRounds
            )
        }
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
        iconName = plan.iconName
        usesCustomIntervals = plan.usesCustomIntervals
        workDuration = plan.workDuration
        restBetweenSets = plan.restBetweenSetsDuration
        restBetweenRounds = plan.restBetweenRoundsDuration
        reminders = Dictionary(uniqueKeysWithValues: plan.reminders.map {
            ($0.weekday, ReminderTime(hour: $0.hour, minute: $0.minute))
        })

        let rounds = plan.orderedRounds
        numberOfRounds = max(rounds.count, 1)
        let firstRoundSets = rounds.first?.orderedSets ?? []
        numberOfSets = max(firstRoundSets.count, 1)
        exerciseNames = firstRoundSets.map(\.exerciseName)
        syncExerciseNamesCount()

        customNumberOfRounds = max(plan.customNumberOfRounds, 1)
        customRestBetweenRounds = plan.customRestBetweenRoundsDuration
        customIntervals = plan.orderedCustomIntervals.map {
            CustomInterval(kind: $0.kind == CustomIntervalKind.rest.rawValue ? .rest : .work, name: $0.name, duration: $0.duration)
        }
    }
}
