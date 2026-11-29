//
//  DefaultWorkoutSeeder.swift
//  Free Workout Interval Timer
//
//  Pre-loads a few starter workouts on first launch, so a new user has
//  something to try before building their own. Gated by a one-time flag,
//  not by "is the list empty" — deleting the presets later shouldn't bring
//  them back.
//

import Foundation
import SwiftData

@MainActor
enum DefaultWorkoutSeeder {
    static func seedIfNeeded(in context: ModelContext) {
        let defaults = UserDefaults.standard
        guard !defaults.bool(forKey: AppSettingsKeys.hasSeededDefaultWorkouts) else { return }

        for (index, draft) in presetDrafts.enumerated() {
            WorkoutRepository.createPlan(from: draft, sortOrder: index, in: context)
        }
        try? context.save()

        defaults.set(true, forKey: AppSettingsKeys.hasSeededDefaultWorkouts)
    }

    private static var presetDrafts: [WorkoutDraft] {
        [stretchDraft, tabataDraft, sprintDraft, absDraft, pyramidCardioDraft]
    }

    private static var stretchDraft: WorkoutDraft {
        var draft = WorkoutDraft()
        draft.name = "Stretch"
        draft.numberOfRounds = 1
        draft.numberOfSets = 15
        draft.workDuration = 30
        draft.restBetweenSets = 0
        draft.restBetweenRounds = 0
        draft.exerciseNames = [
            "Downward Dog",
            "Cobra",
            "Child Pose",
            "Butterfly",
            "Toe-Touch",
            "Right Ankle Roll",
            "Left Ankle Roll",
            "Right Lunge",
            "Right Pigeon",
            "Left Lunge",
            "Left Pigeon",
            "Stand Up - Right Quad",
            "Left Quad",
            "Right Shoulder",
            "Left Shoulder",
        ]
        return draft
    }

    private static var tabataDraft: WorkoutDraft {
        var draft = WorkoutDraft()
        draft.name = "Tabata Basics"
        draft.numberOfRounds = 4
        draft.numberOfSets = 4
        draft.workDuration = 20
        draft.restBetweenSets = 10
        draft.restBetweenRounds = 10
        draft.exerciseNames = ["Jumping Jacks", "Squats", "Mountain Climbers", "Push-ups"]
        return draft
    }

    private static var sprintDraft: WorkoutDraft {
        var draft = WorkoutDraft()
        draft.name = "Sprint"
        draft.numberOfRounds = 4
        draft.numberOfSets = 2
        draft.workDuration = 10
        draft.restBetweenSets = 30
        draft.restBetweenRounds = 60
        draft.exerciseNames = ["Sprint", "Sprint"]
        return draft
    }

    private static var absDraft: WorkoutDraft {
        var draft = WorkoutDraft()
        draft.name = "Abs"
        draft.numberOfRounds = 1
        draft.numberOfSets = 10
        draft.workDuration = 25
        draft.restBetweenSets = 5
        draft.restBetweenRounds = 0
        draft.exerciseNames = [
            "Plank",
            "Mountain Climbers",
            "Leg Raises",
            "Flutter Kicks",
            "Bicycle Crunches",
            "Scissor Kicks",
            "Crunches",
            "Russian Twists",
            "Heel Taps",
            "Hollow Hold",
        ]
        return draft
    }

    /// Showcases Custom Intervals mode: an irregular pyramid of durations
    /// (not a uniform work/rest grid), with an explicit rest between each
    /// exercise but none auto-inserted — and a single, longer rest only
    /// between the two rounds.
    private static var pyramidCardioDraft: WorkoutDraft {
        var draft = WorkoutDraft()
        draft.name = "Pyramid Cardio"
        draft.usesCustomIntervals = true
        draft.customNumberOfRounds = 2
        draft.customRestBetweenRounds = 30
        draft.customIntervals = [
            CustomInterval(kind: .work, name: "Jump Squats", duration: 20),
            CustomInterval(kind: .rest, name: "", duration: 5),
            CustomInterval(kind: .work, name: "Mountain Climbers", duration: 40),
            CustomInterval(kind: .rest, name: "", duration: 5),
            CustomInterval(kind: .work, name: "Squats", duration: 60),
            CustomInterval(kind: .rest, name: "", duration: 5),
            CustomInterval(kind: .work, name: "Push-ups", duration: 40),
            CustomInterval(kind: .rest, name: "", duration: 5),
            CustomInterval(kind: .work, name: "High Knees", duration: 20),
        ]
        return draft
    }
}
