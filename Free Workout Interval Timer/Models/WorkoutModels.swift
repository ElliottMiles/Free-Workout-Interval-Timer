//
//  WorkoutModels.swift
//  Free Workout Interval Timer
//
//  SwiftData persistence models for a saved workout.
//

import Foundation
import SwiftData

@Model
final class WorkoutPlan {
    var id: UUID
    var name: String
    var createdAt: Date
    /// Position in the saved-workouts list; lower sorts first.
    var sortOrder: Int

    var workDuration: TimeInterval
    var restBetweenSetsDuration: TimeInterval
    var restBetweenRoundsDuration: TimeInterval

    @Relationship(deleteRule: .cascade, inverse: \WorkoutRound.plan)
    var rounds: [WorkoutRound] = []

    @Relationship(deleteRule: .cascade, inverse: \WorkoutReminder.plan)
    var reminders: [WorkoutReminder] = []

    init(
        id: UUID = UUID(),
        name: String,
        createdAt: Date = .now,
        sortOrder: Int,
        workDuration: TimeInterval,
        restBetweenSetsDuration: TimeInterval,
        restBetweenRoundsDuration: TimeInterval
    ) {
        self.id = id
        self.name = name
        self.createdAt = createdAt
        self.sortOrder = sortOrder
        self.workDuration = workDuration
        self.restBetweenSetsDuration = restBetweenSetsDuration
        self.restBetweenRoundsDuration = restBetweenRoundsDuration
    }

    /// Rounds in program order.
    var orderedRounds: [WorkoutRound] {
        rounds.sorted { $0.index < $1.index }
    }
}

@Model
final class WorkoutRound {
    var index: Int
    var plan: WorkoutPlan?

    @Relationship(deleteRule: .cascade, inverse: \WorkoutSet.round)
    var sets: [WorkoutSet] = []

    init(index: Int, plan: WorkoutPlan? = nil) {
        self.index = index
        self.plan = plan
    }

    /// Sets in program order.
    var orderedSets: [WorkoutSet] {
        sets.sorted { $0.index < $1.index }
    }
}

@Model
final class WorkoutSet {
    var index: Int
    var exerciseName: String
    var round: WorkoutRound?

    init(index: Int, exerciseName: String, round: WorkoutRound? = nil) {
        self.index = index
        self.exerciseName = exerciseName
        self.round = round
    }
}

/// A user-scheduled reminder to do a workout on a given day of the week, at
/// a given time. `weekday` matches `Calendar`'s weekday component (1 = Sunday
/// ... 7 = Saturday), so it can be fed straight into a notification trigger.
@Model
final class WorkoutReminder {
    var weekday: Int
    var hour: Int
    var minute: Int
    var plan: WorkoutPlan?

    init(weekday: Int, hour: Int, minute: Int, plan: WorkoutPlan? = nil) {
        self.weekday = weekday
        self.hour = hour
        self.minute = minute
        self.plan = plan
    }
}
