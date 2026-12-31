//
//  DebugHistorySeeder.swift
//  Free Workout Interval Timer
//
//  DEBUG BUILDS ONLY — compiled out of release/App Store builds. Opening
//  `freeworkoutintervaltimer://debug-seed-history` fills History with about
//  14 months of fake workouts (replacing any logged ones) so the period
//  navigation can be tried without waiting weeks. `debug-clear-history`
//  removes all logged workouts.
//

#if DEBUG
import Foundation
import SwiftData

enum DebugHistorySeeder {
    /// Returns true if `url` was a debug command and has been handled.
    @MainActor
    static func handle(_ url: URL, in context: ModelContext) -> Bool {
        switch url.host {
        case "debug-seed-history":
            clear(in: context)
            seed(in: context)
            return true
        case "debug-clear-history":
            clear(in: context)
            return true
        default:
            return false
        }
    }

    private static func clear(in context: ModelContext) {
        let existing = (try? context.fetch(FetchDescriptor<WorkoutSession>())) ?? []
        existing.forEach(context.delete)
        try? context.save()
    }

    private static func seed(in context: ModelContext) {
        let calendar = Calendar.current
        let names = ["Full Body Burn", "Boxing Rounds", "Quick HIIT", "Core Crusher"]
        let today = calendar.startOfDay(for: .now)
        for daysAgo in 0..<430 {
            // A repeatable pattern: roughly 4 workouts in 7 days, with a
            // couple of lazy stretches so some weeks/months are empty.
            let lazyStretch = (daysAgo / 9) % 5 == 4
            guard !lazyStretch, (daysAgo * 5 + 2) % 7 < 4 else { continue }
            guard let day = calendar.date(byAdding: .day, value: -daysAgo, to: today),
                  let start = calendar.date(byAdding: .hour, value: 7 + (daysAgo % 3) * 4, to: day) else { continue }
            let minutes = 12 + (daysAgo * 7) % 35
            context.insert(WorkoutSession(
                workoutName: names[daysAgo % names.count],
                planID: nil,
                startedAt: start,
                activeSeconds: TimeInterval(minutes * 60),
                // Every fourth one "ended early", to exercise the checkmarks.
                completed: daysAgo % 4 != 1
            ))
        }
        try? context.save()
    }
}
#endif
