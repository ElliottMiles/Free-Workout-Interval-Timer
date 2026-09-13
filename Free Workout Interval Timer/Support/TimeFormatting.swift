//
//  TimeFormatting.swift
//  Free Workout Interval Timer
//

import Foundation

extension TimeInterval {
    /// Formats as "M:SS", e.g. 90 -> "1:30".
    var minutesSecondsString: String {
        let total = Int(rounded())
        let minutes = total / 60
        let seconds = total % 60
        return String(format: "%d:%02d", minutes, seconds)
    }

    /// Formats a longer duration as "1h 12m" / "45m" / "30s".
    var approximateDurationString: String {
        let total = Int(rounded())
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let seconds = total % 60

        if hours > 0 {
            return "\(hours)h \(minutes)m"
        } else if minutes > 0 {
            return "\(minutes)m"
        } else {
            return "\(seconds)s"
        }
    }

    /// Formats a duration to the second: "1h 12m 30s" / "12m 30s" / "45s".
    var exactDurationString: String {
        let total = Int(rounded())
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let seconds = total % 60

        if hours > 0 {
            return "\(hours)h \(minutes)m \(seconds)s"
        } else if minutes > 0 {
            return "\(minutes)m \(seconds)s"
        } else {
            return "\(seconds)s"
        }
    }
}
