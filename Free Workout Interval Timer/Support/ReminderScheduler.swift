//
//  ReminderScheduler.swift
//  Free Workout Interval Timer
//
//  Schedules and cancels local notifications for every workout's user-set
//  reminders. Everything here is local (no backend, no push) — notifications
//  are only ever ones the user explicitly scheduled for themselves.
//
//  A reminder repeats weekly, but a plain repeating UNNotificationRequest
//  would lock its message text forever. To keep the wording fresh, each
//  reminder is instead scheduled as a batch of one-off occurrences, each
//  drawing a different message from the pool. Since iOS caps an app at 64
//  pending local notifications total, that batch can't just be "N weeks per
//  reminder" — with enough workouts and days, that overflows the cap and
//  starts silently failing to schedule. Instead, `resyncAll` looks at every
//  workout's reminders together, lays out their occurrences chronologically,
//  and keeps only the soonest 64 (never looking further than 8 weeks out
//  regardless, since nothing needs scheduling that far ahead). It re-runs on
//  every foreground and after any reminder edit, so the budget is always
//  spent on what's actually coming up next.

import Foundation
import SwiftData
import UserNotifications

enum ReminderMessageLibrary {
    /// Each message contains one `%@`, filled in with the workout's name.
    static let messages = [
        "No excuses. %@ starts now.",
        "Future you is counting on you to show up for %@.",
        "%@ won't do itself. Let's go.",
        "You said you'd do %@ today. Prove it.",
        "One step closer to the best version of you — %@ time.",
        "The hardest part is starting. Let's crush %@.",
        "Discomfort now, pride later. Time for %@.",
        "Champions don't skip %@. Neither do you.",
        "%@ is calling. Answer it.",
    ]
}

enum ReminderScheduler {
    /// iOS's actual hard ceiling on pending local notifications per app.
    private static let maxScheduled = 64
    /// Never schedule further out than this even if the 64-notification
    /// budget hasn't been used up — nothing needs an alert set months away.
    private static let maxWeeksAhead = 8

    private static let identifierPrefix = "reminder."

    private static func identifierPrefix(planID: String) -> String {
        "\(identifierPrefix)\(planID)."
    }

    private struct PlannedOccurrence {
        let planID: String
        let workoutName: String
        let weekday: Int
        let occurrenceIndex: Int
        let fireDate: Date
    }

    /// Re-syncs every workout's reminders against one shared, app-wide
    /// budget: the soonest 64 occurrences across every workout, never more
    /// than 8 weeks out. Call this whenever the app becomes active or any
    /// workout's reminders (or its name, or its list of workouts) change.
    static func resyncAll(in context: ModelContext) async {
        let plans = (try? context.fetch(FetchDescriptor<WorkoutPlan>())) ?? []
        let planReminders = plans.compactMap { plan -> (planID: String, workoutName: String, reminders: [(weekday: Int, hour: Int, minute: Int)])? in
            let reminders = plan.reminders.map { (weekday: $0.weekday, hour: $0.hour, minute: $0.minute) }
            guard !reminders.isEmpty else { return nil }
            return (planID: plan.id.uuidString, workoutName: plan.name, reminders: reminders)
        }

        let center = UNUserNotificationCenter.current()

        // Clear every reminder notification this app has pending. The pass
        // below rebuilds the full schedule from scratch against the shared
        // budget, so patching per plan would just reintroduce the overflow
        // problem this whole approach exists to avoid.
        let pending = await center.pendingNotificationRequests()
        let staleIDs = pending.map(\.identifier).filter { $0.hasPrefix(identifierPrefix) }
        center.removePendingNotificationRequests(withIdentifiers: staleIDs)

        guard !planReminders.isEmpty else { return }

        let settings = await center.notificationSettings()
        guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else { return }

        let calendar = Calendar.current
        let now = Date()
        guard let horizon = calendar.date(byAdding: .weekOfYear, value: maxWeeksAhead, to: now) else { return }

        var allOccurrences: [PlannedOccurrence] = []
        for plan in planReminders {
            for reminder in plan.reminders {
                var matching = DateComponents()
                matching.weekday = reminder.weekday
                matching.hour = reminder.hour
                matching.minute = reminder.minute
                matching.second = 0

                var searchDate = now
                var occurrenceIndex = 0
                while let fireDate = calendar.nextDate(after: searchDate, matching: matching, matchingPolicy: .nextTime),
                      fireDate <= horizon {
                    allOccurrences.append(PlannedOccurrence(
                        planID: plan.planID,
                        workoutName: plan.workoutName,
                        weekday: reminder.weekday,
                        occurrenceIndex: occurrenceIndex,
                        fireDate: fireDate
                    ))
                    searchDate = fireDate
                    occurrenceIndex += 1
                }
            }
        }

        allOccurrences.sort { $0.fireDate < $1.fireDate }

        var messagePool: [String] = []
        func nextMessage() -> String {
            if messagePool.isEmpty { messagePool = ReminderMessageLibrary.messages.shuffled() }
            return messagePool.removeFirst()
        }

        for occurrence in allOccurrences.prefix(maxScheduled) {
            let content = UNMutableNotificationContent()
            content.title = "Time to Train"
            content.body = String(format: nextMessage(), occurrence.workoutName)
            content.sound = .default

            let fireComponents = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: occurrence.fireDate)
            let trigger = UNCalendarNotificationTrigger(dateMatching: fireComponents, repeats: false)
            let request = UNNotificationRequest(
                identifier: "\(identifierPrefix(planID: occurrence.planID))\(occurrence.weekday).\(occurrence.occurrenceIndex)",
                content: content,
                trigger: trigger
            )
            try? await center.add(request)
        }
    }

    static func requestAuthorizationIfNeeded() async {
        let center = UNUserNotificationCenter.current()
        let settings = await center.notificationSettings()
        if settings.authorizationStatus == .notDetermined {
            _ = try? await center.requestAuthorization(options: [.alert, .sound])
        }
    }

    static func authorizationStatus() async -> UNAuthorizationStatus {
        await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }
}
