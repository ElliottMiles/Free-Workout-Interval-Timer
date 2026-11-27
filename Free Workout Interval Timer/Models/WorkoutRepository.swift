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
            workDuration: draft.workDuration,
            restBetweenSetsDuration: draft.restBetweenSets,
            restBetweenRoundsDuration: draft.restBetweenRounds
        )
        context.insert(plan)
        rebuildRounds(of: plan, from: draft)
        rebuildReminders(of: plan, from: draft, in: context)
        syncReminderNotifications(for: plan)
        return plan
    }

    static func update(_ plan: WorkoutPlan, with draft: WorkoutDraft, in context: ModelContext) {
        plan.name = draft.trimmedName
        plan.workDuration = draft.workDuration
        plan.restBetweenSetsDuration = draft.restBetweenSets
        plan.restBetweenRoundsDuration = draft.restBetweenRounds

        for round in plan.rounds {
            context.delete(round)
        }
        plan.rounds = []

        rebuildRounds(of: plan, from: draft)
        rebuildReminders(of: plan, from: draft, in: context)
        syncReminderNotifications(for: plan)
    }

    @discardableResult
    static func duplicate(_ plan: WorkoutPlan, sortOrder: Int, in context: ModelContext) -> WorkoutPlan {
        var draft = WorkoutDraft(plan: plan)
        draft.name = "\(draft.trimmedName) Copy"
        return createPlan(from: draft, sortOrder: sortOrder, in: context)
    }

    static func delete(_ plan: WorkoutPlan, in context: ModelContext) {
        let planID = plan.id.uuidString
        context.delete(plan)
        Task { await ReminderScheduler.cancel(planID: planID) }
    }

    private static func rebuildReminders(of plan: WorkoutPlan, from draft: WorkoutDraft, in context: ModelContext) {
        for reminder in plan.reminders {
            context.delete(reminder)
        }
        plan.reminders = draft.reminders.map { weekday, time in
            WorkoutReminder(weekday: weekday, hour: time.hour, minute: time.minute, plan: plan)
        }
    }

    /// Fire-and-forget: refreshes this plan's scheduled local notifications
    /// to match its current reminders. Values are copied out to plain types
    /// first so the background task never touches the SwiftData model.
    private static func syncReminderNotifications(for plan: WorkoutPlan) {
        let planID = plan.id.uuidString
        let workoutName = plan.name
        let reminders = plan.reminders.map { (weekday: $0.weekday, hour: $0.hour, minute: $0.minute) }
        Task {
            await ReminderScheduler.sync(planID: planID, workoutName: workoutName, reminders: reminders)
        }
    }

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

    func totalDuration(warmupDuration: TimeInterval, cooldownDuration: TimeInterval) -> TimeInterval {
        WorkoutBuilder.totalDuration(for: blueprint, warmupDuration: warmupDuration, cooldownDuration: cooldownDuration)
    }

    var roundCount: Int { rounds.count }
    var setCount: Int { orderedRounds.first?.sets.count ?? 0 }
}
