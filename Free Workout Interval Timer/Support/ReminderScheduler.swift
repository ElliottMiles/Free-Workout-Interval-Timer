//
//  ReminderScheduler.swift
//  Free Workout Interval Timer
//
//  Schedules and cancels local notifications for a workout's user-set
//  reminders. Everything here is local (no backend, no push) — notifications
//  are only ever ones the user explicitly scheduled for themselves.
//
//  A reminder repeats weekly, but a plain repeating UNNotificationRequest
//  would lock its message text forever. To keep the wording fresh, each
//  reminder is instead scheduled as a short batch of one-off occurrences
//  (`weeksAhead`), each drawing a different message from the pool. The batch
//  is refreshed (`resyncAll`) every time the app comes to the foreground, so
//  it never runs dry and never needs a server.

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
    /// How many weeks of occurrences to keep scheduled per reminder. Kept
    /// modest since iOS caps an app at 64 pending local notifications total
    /// across every workout; `resyncAll` tops this back up on every
    /// foreground, so it doesn't need to be large.
    private static let weeksAhead = 4

    private static func identifierPrefix(planID: String) -> String {
        "reminder.\(planID)."
    }

    /// Replaces all pending notifications for one plan with a fresh batch
    /// built from its current reminders. Safe to call with an empty
    /// `reminders` array to simply clear a plan's notifications.
    static func sync(planID: String, workoutName: String, reminders: [(weekday: Int, hour: Int, minute: Int)]) async {
        let center = UNUserNotificationCenter.current()
        let prefix = identifierPrefix(planID: planID)

        let pending = await center.pendingNotificationRequests()
        let staleIDs = pending.map(\.identifier).filter { $0.hasPrefix(prefix) }
        center.removePendingNotificationRequests(withIdentifiers: staleIDs)

        guard !reminders.isEmpty else { return }

        let settings = await center.notificationSettings()
        guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else { return }

        var messagePool: [String] = []
        func nextMessage() -> String {
            if messagePool.isEmpty { messagePool = ReminderMessageLibrary.messages.shuffled() }
            return messagePool.removeFirst()
        }

        let calendar = Calendar.current
        for reminder in reminders {
            var matching = DateComponents()
            matching.weekday = reminder.weekday
            matching.hour = reminder.hour
            matching.minute = reminder.minute
            matching.second = 0

            var searchDate = Date()
            for occurrence in 0..<weeksAhead {
                guard let fireDate = calendar.nextDate(after: searchDate, matching: matching, matchingPolicy: .nextTime) else { break }
                searchDate = fireDate

                let content = UNMutableNotificationContent()
                content.title = "Time to Train"
                content.body = String(format: nextMessage(), workoutName)
                content.sound = .default

                let fireComponents = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: fireDate)
                let trigger = UNCalendarNotificationTrigger(dateMatching: fireComponents, repeats: false)
                let request = UNNotificationRequest(
                    identifier: "\(prefix)\(reminder.weekday).\(occurrence)",
                    content: content,
                    trigger: trigger
                )
                try? await center.add(request)
            }
        }
    }

    /// Cancels every pending notification for one plan (e.g. on delete).
    static func cancel(planID: String) async {
        let center = UNUserNotificationCenter.current()
        let prefix = identifierPrefix(planID: planID)
        let pending = await center.pendingNotificationRequests()
        let staleIDs = pending.map(\.identifier).filter { $0.hasPrefix(prefix) }
        center.removePendingNotificationRequests(withIdentifiers: staleIDs)
    }

    /// Re-syncs every plan's reminders, refilling each one's batch of
    /// upcoming occurrences. Call this whenever the app becomes active.
    static func resyncAll(in context: ModelContext) async {
        let plans = (try? context.fetch(FetchDescriptor<WorkoutPlan>())) ?? []
        for plan in plans {
            let reminders = plan.reminders.map { (weekday: $0.weekday, hour: $0.hour, minute: $0.minute) }
            guard !reminders.isEmpty else { continue }
            await sync(planID: plan.id.uuidString, workoutName: plan.name, reminders: reminders)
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
