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

    /// Which of the two independent configurations below is currently
    /// active. Both are always kept up to date regardless of which one this
    /// is — switching never discards the other.
    var usesCustomIntervals: Bool = false

    /// An SF Symbol name picked by the user (one of `WorkoutIcon.choices`), or
    /// nil to have the icon chosen automatically from the workout's name.
    var iconName: String?

    // MARK: Structured configuration (rounds/sets/exercises below)
    var workDuration: TimeInterval
    var restBetweenSetsDuration: TimeInterval
    var restBetweenRoundsDuration: TimeInterval

    // MARK: Custom Intervals configuration (customIntervals relationship below)
    /// Custom Intervals has no `WorkoutRound` children to count rounds from
    /// (unlike Structured, which derives its round count from
    /// `rounds.count`), so it needs this explicit field instead.
    var customNumberOfRounds: Int = 1
    var customRestBetweenRoundsDuration: TimeInterval = 60

    @Relationship(deleteRule: .cascade, inverse: \WorkoutRound.plan)
    var rounds: [WorkoutRound] = []

    @Relationship(deleteRule: .cascade, inverse: \WorkoutCustomInterval.plan)
    var customIntervals: [WorkoutCustomInterval] = []

    @Relationship(deleteRule: .cascade, inverse: \WorkoutReminder.plan)
    var reminders: [WorkoutReminder] = []

    init(
        id: UUID = UUID(),
        name: String,
        createdAt: Date = .now,
        sortOrder: Int,
        usesCustomIntervals: Bool,
        workDuration: TimeInterval,
        restBetweenSetsDuration: TimeInterval,
        restBetweenRoundsDuration: TimeInterval,
        customNumberOfRounds: Int,
        customRestBetweenRoundsDuration: TimeInterval
    ) {
        self.id = id
        self.name = name
        self.createdAt = createdAt
        self.sortOrder = sortOrder
        self.usesCustomIntervals = usesCustomIntervals
        self.workDuration = workDuration
        self.restBetweenSetsDuration = restBetweenSetsDuration
        self.restBetweenRoundsDuration = restBetweenRoundsDuration
        self.customNumberOfRounds = customNumberOfRounds
        self.customRestBetweenRoundsDuration = customRestBetweenRoundsDuration
    }

    /// Rounds in program order.
    var orderedRounds: [WorkoutRound] {
        rounds.sorted { $0.index < $1.index }
    }

    /// Custom intervals in program order.
    var orderedCustomIntervals: [WorkoutCustomInterval] {
        customIntervals.sorted { $0.index < $1.index }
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

/// One entry in a Custom Intervals workout's explicit sequence: a work
/// interval (with its own name) or a rest interval, played back exactly as
/// entered rather than expanded from a uniform duration. `kind` stores
/// `CustomIntervalKind`'s raw value ("work" or "rest").
@Model
final class WorkoutCustomInterval {
    var index: Int
    var kind: String
    var name: String
    var duration: TimeInterval
    var plan: WorkoutPlan?

    init(index: Int, kind: String, name: String, duration: TimeInterval, plan: WorkoutPlan? = nil) {
        self.index = index
        self.kind = kind
        self.name = name
        self.duration = duration
        self.plan = plan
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
