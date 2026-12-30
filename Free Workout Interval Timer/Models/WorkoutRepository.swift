//
//  WorkoutRepository.swift
//  Free Workout Interval Timer
//
//  Translates between WorkoutDraft (the setup form's value type) and the
//  persisted SwiftData WorkoutPlan graph.
//

import Foundation
import SwiftData

enum WorkoutRepository {
    @discardableResult
    static func createPlan(from draft: WorkoutDraft, sortOrder: Int, in context: ModelContext) -> WorkoutPlan {
        let plan = WorkoutPlan(
            name: draft.trimmedName,
            sortOrder: sortOrder,
            usesCustomIntervals: draft.usesCustomIntervals,
            workDuration: draft.workDuration,
            restBetweenSetsDuration: draft.restBetweenSets,
            restBetweenRoundsDuration: draft.restBetweenRounds,
            customNumberOfRounds: draft.customNumberOfRounds,
            customRestBetweenRoundsDuration: draft.customRestBetweenRounds
        )
        plan.iconName = draft.iconName
        context.insert(plan)
        rebuildRounds(of: plan, from: draft)
        rebuildCustomIntervals(of: plan, from: draft, in: context)
        rebuildReminders(of: plan, from: draft, in: context)
        syncReminderNotifications(in: context)
        return plan
    }

    static func update(_ plan: WorkoutPlan, with draft: WorkoutDraft, in context: ModelContext) {
        plan.name = draft.trimmedName
        plan.iconName = draft.iconName
        plan.usesCustomIntervals = draft.usesCustomIntervals
        plan.workDuration = draft.workDuration
        plan.restBetweenSetsDuration = draft.restBetweenSets
        plan.restBetweenRoundsDuration = draft.restBetweenRounds
        plan.customNumberOfRounds = draft.customNumberOfRounds
        plan.customRestBetweenRoundsDuration = draft.customRestBetweenRounds

        for round in plan.rounds {
            context.delete(round)
        }
        plan.rounds = []

        rebuildRounds(of: plan, from: draft)
        rebuildCustomIntervals(of: plan, from: draft, in: context)
        rebuildReminders(of: plan, from: draft, in: context)
        syncReminderNotifications(in: context)
    }

    @discardableResult
    static func duplicate(_ plan: WorkoutPlan, sortOrder: Int, in context: ModelContext) -> WorkoutPlan {
        var draft = WorkoutDraft(plan: plan)
        draft.name = "\(draft.trimmedName) Copy"
        return createPlan(from: draft, sortOrder: sortOrder, in: context)
    }

    static func delete(_ plan: WorkoutPlan, in context: ModelContext) {
        context.delete(plan)
        syncReminderNotifications(in: context)
    }

    /// Appends " (2)", " (3)", etc. only as needed to make `baseName`
    /// unique against `existingNames` — an already-unique name is returned
    /// unchanged.
    static func uniqueName(for baseName: String, avoiding existingNames: [String]) -> String {
        guard existingNames.contains(baseName) else { return baseName }
        var suffix = 2
        while existingNames.contains("\(baseName) (\(suffix))") {
            suffix += 1
        }
        return "\(baseName) (\(suffix))"
    }

    private static func rebuildReminders(of plan: WorkoutPlan, from draft: WorkoutDraft, in context: ModelContext) {
        for reminder in plan.reminders {
            context.delete(reminder)
        }
        plan.reminders = draft.reminders.map { weekday, time in
            WorkoutReminder(weekday: weekday, hour: time.hour, minute: time.minute, plan: plan)
        }
    }

    /// Always rebuilds the Custom Intervals list from the draft, regardless
    /// of which configuration is currently active — Structured and Custom
    /// Intervals are independent and neither is ever cleared because of the
    /// other's mode.
    private static func rebuildCustomIntervals(of plan: WorkoutPlan, from draft: WorkoutDraft, in context: ModelContext) {
        for interval in plan.customIntervals {
            context.delete(interval)
        }
        plan.customIntervals = draft.normalizedCustomIntervals.enumerated().map { index, interval in
            WorkoutCustomInterval(index: index, kind: interval.kind.rawValue, name: interval.name, duration: interval.duration, plan: plan)
        }
    }

    /// Fire-and-forget: re-syncs every workout's scheduled local
    /// notifications against the shared app-wide budget. A change to one
    /// plan's reminders can shift how much of that budget every other plan
    /// gets, so this always re-syncs everything, not just the plan that
    /// changed.
    private static func syncReminderNotifications(in context: ModelContext) {
        Task {
            await ReminderScheduler.resyncAll(in: context)
        }
    }

    /// Always rebuilds this plan's `WorkoutRound`/`WorkoutSet` children from
    /// the draft's Structured fields, regardless of which configuration is
    /// currently active — see `rebuildCustomIntervals`.
    private static func rebuildRounds(of plan: WorkoutPlan, from draft: WorkoutDraft) {
        let names = draft.normalizedExerciseNames
        var rounds: [WorkoutRound] = []
        rounds.reserveCapacity(draft.numberOfRounds)

        for roundIndex in 0..<draft.numberOfRounds {
            let round = WorkoutRound(index: roundIndex, plan: plan)
            round.sets = names.enumerated().map { setIndex, exerciseName in
                WorkoutSet(index: setIndex, exerciseName: exerciseName, round: round)
            }
            rounds.append(round)
        }

        plan.rounds = rounds
    }
}

extension WorkoutPlan {
    var blueprint: WorkoutBlueprint {
        if usesCustomIntervals {
            let intervals = orderedCustomIntervals.map { interval in
                CustomInterval(
                    kind: interval.kind == CustomIntervalKind.rest.rawValue ? .rest : .work,
                    name: interval.name,
                    duration: interval.duration
                )
            }
            return WorkoutBlueprint(
                rounds: [],
                workDuration: workDuration,
                restBetweenSetsDuration: restBetweenSetsDuration,
                restBetweenRoundsDuration: customRestBetweenRoundsDuration,
                customIntervals: intervals,
                customRoundCount: customNumberOfRounds
            )
        }
        let rounds = orderedRounds.map { round in
            round.orderedSets.map(\.exerciseName)
        }
        return WorkoutBlueprint(
            rounds: rounds,
            workDuration: workDuration,
            restBetweenSetsDuration: restBetweenSetsDuration,
            restBetweenRoundsDuration: restBetweenRoundsDuration
        )
    }

    /// The symbol shown for this workout on Home: the user's pick, or one
    /// guessed from its name and exercises.
    var iconSymbol: String {
        let exerciseNames = usesCustomIntervals
            ? orderedCustomIntervals.filter { $0.kind == CustomIntervalKind.work.rawValue }.map(\.name)
            : (orderedRounds.first?.orderedSets.map(\.exerciseName) ?? [])
        return WorkoutIcon.symbol(custom: iconName, name: name, exerciseNames: exerciseNames)
    }

    func totalDuration(warmupDuration: TimeInterval, cooldownDuration: TimeInterval) -> TimeInterval {
        WorkoutBuilder.totalDuration(for: blueprint, warmupDuration: warmupDuration, cooldownDuration: cooldownDuration)
    }

    /// Structured plans count their actual `WorkoutRound` children; Custom
    /// Intervals plans have none, so they read the explicit
    /// `customNumberOfRounds` field instead.
    var roundCount: Int { usesCustomIntervals ? customNumberOfRounds : rounds.count }

    /// Number of exercises per round: Structured plans count their sets;
    /// Custom Intervals plans count only their work entries (rest entries
    /// aren't "exercises").
    var setCount: Int {
        usesCustomIntervals
            ? orderedCustomIntervals.filter { $0.kind == CustomIntervalKind.work.rawValue }.count
            : (orderedRounds.first?.sets.count ?? 0)
    }
}
