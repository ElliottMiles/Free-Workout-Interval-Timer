//
//  WorkoutSession.swift
//  Free Workout Interval Timer
//
//  One logged workout, shown on the History screen. Stored on the device
//  only. The workout's name is copied in at the time, so renaming or deleting
//  the workout later never changes or erases its history.
//

import Foundation
import SwiftData

@Model
final class WorkoutSession {
    /// Anything shorter than this isn't logged at all.
    static let minimumRecordedDuration: TimeInterval = 60

    var id: UUID = UUID()
    var workoutName: String = ""
    /// The `WorkoutPlan` this was started from, if it had been saved. Only
    /// used to find "the last workout you did" — the plan may be gone now.
    var planID: UUID?
    var startedAt: Date = Date.now
    /// Time actually spent working out: pauses don't count, and skipping
    /// ahead doesn't add the skipped time.
    var activeSeconds: TimeInterval = 0
    /// Whether the workout was played through to its end (as opposed to
    /// being closed partway). Only these earn a checkmark on the Home week
    /// card. The stored default is `true` so any session logged before this
    /// existed keeps its checkmark — new sessions start out `false`.
    var completed: Bool = true

    init(workoutName: String, planID: UUID?, startedAt: Date, activeSeconds: TimeInterval, completed: Bool = false) {
        self.workoutName = workoutName
        self.planID = planID
        self.startedAt = startedAt
        self.activeSeconds = activeSeconds
        self.completed = completed
    }
}

extension WorkoutSession {
    var historyEntry: HistoryEntry {
        HistoryEntry(date: startedAt, seconds: activeSeconds, completed: completed)
    }
}
