//
//  ReminderTime.swift
//  Free Workout Interval Timer
//
//  Value types for the "Reminders" section of a workout's setup form: which
//  days of the week to remind the user, and at what time on each.
//

import Foundation

/// A day of the week, matching `Calendar`'s `weekday` component (1 = Sunday
/// ... 7 = Saturday) so it can be fed straight into a notification trigger.
enum Weekday: Int, CaseIterable, Identifiable {
    case sunday = 1, monday, tuesday, wednesday, thursday, friday, saturday

    var id: Int { rawValue }

    var name: String {
        switch self {
        case .sunday: "Sunday"
        case .monday: "Monday"
        case .tuesday: "Tuesday"
        case .wednesday: "Wednesday"
        case .thursday: "Thursday"
        case .friday: "Friday"
        case .saturday: "Saturday"
        }
    }
}

/// A clock time (no date) for a reminder, stored as 24-hour hour/minute.
struct ReminderTime: Equatable {
    var hour: Int
    var minute: Int

    static let defaultTime = ReminderTime(hour: 7, minute: 0)

    var displayString: String {
        var components = DateComponents()
        components.hour = hour
        components.minute = minute
        let date = Calendar.current.date(from: components) ?? Date()
        let formatter = DateFormatter()
        formatter.dateFormat = "h:mm a"
        return formatter.string(from: date)
    }
}
