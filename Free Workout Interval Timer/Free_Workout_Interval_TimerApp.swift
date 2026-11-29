//
//  Free_Workout_Interval_TimerApp.swift
//  Free Workout Interval Timer
//
//  Created by Agent Sandbox on 9/9/26.
//

import SwiftUI
import SwiftData

@main
struct Free_Workout_Interval_TimerApp: App {
    var sharedModelContainer: ModelContainer = {
        let schema = Schema([
            WorkoutPlan.self,
            WorkoutRound.self,
            WorkoutSet.self,
            WorkoutCustomInterval.self,
            WorkoutReminder.self,
        ])
        let modelConfiguration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)

        do {
            let container = try ModelContainer(for: schema, configurations: [modelConfiguration])
            DefaultWorkoutSeeder.seedIfNeeded(in: container.mainContext)
            return container
        } catch {
            fatalError("Could not create ModelContainer: \(error)")
        }
    }()

    var body: some Scene {
        WindowGroup {
            SavedWorkoutsListView()
                .preferredColorScheme(.dark)
        }
        .modelContainer(sharedModelContainer)
    }
}
