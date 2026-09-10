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
