//
//  HistoryCalculator.swift
//  Free Workout Interval Timer
//
//  Pure date math for the History screen and the Home "This week" card: turns
//  a list of logged sessions into headline totals, chart buckets, and a
//  comparison with the previous period. No SwiftUI or SwiftData, so it can
//  be checked on its own.
//

import Foundation

/// One logged workout, reduced to what the math needs.
struct HistoryEntry: Equatable {
    let date: Date
    let seconds: TimeInterval
    /// Played through to the end, not just started and closed.
    var completed: Bool = true
}

enum HistoryRange: String, CaseIterable, Identifiable {
    case week
    case month
    case year
    case all

    var id: String { rawValue }

    var title: String {
        switch self {
        case .week: "Week"
        case .month: "Month"
        case .year: "Year"
        case .all: "All"
        }
    }
}

/// One bar of the chart.
struct HistoryBucket: Identifiable, Equatable {
    let id: Int
    /// Short label under the bar, e.g. "M", "W2", "J", "2025".
    let axisLabel: String
    /// Longer name shown when the bar is selected, e.g. "Wed", "Week 2".
    let caption: String
    let seconds: TimeInterval
    /// Whether this is the bucket that contains today.
    let isCurrent: Bool
    /// How many workouts in this bucket were played through to the end.
    /// Only filled in for Week buckets (it drives the Home checkmarks).
    var completedCount: Int = 0
}

/// How this period compares with the one before it.
struct HistoryComparison: Equatable {
    /// "last week" / "last month".
    let periodName: String
    let countDelta: Int
    let secondsDelta: TimeInterval
}

struct HistorySummary: Equatable {
    let range: HistoryRange
    let workoutCount: Int
    let totalSeconds: TimeInterval
    let chartTitle: String
    let buckets: [HistoryBucket]
    /// Nil for Year / All, and whenever the previous period has no workouts
    /// to compare against.
    let comparison: HistoryComparison?
    /// The bucket to highlight until the user taps another one.
    let defaultSelection: Int
    /// Names the period shown: "This week", "Last month", "Dec 8 – 14", "2024".
    var periodTitle: String = ""
}

enum HistoryCalculator {
    /// - Parameter periodsBack: 0 is the current week / month / year, 1 the one
    ///   before it, and so on. Ignored for `.all`.
    static func summary(
        range: HistoryRange,
        entries: [HistoryEntry],
        periodsBack: Int = 0,
        now: Date = .now,
        calendar: Calendar = .current
    ) -> HistorySummary {
        let back = range == .all ? 0 : max(0, periodsBack)
        let reference = back == 0 ? now : shifted(now, range: range, periods: back, calendar)

        var result: HistorySummary
        switch range {
        case .week: result = weekSummary(entries, reference, calendar)
        case .month: result = monthSummary(entries, reference, calendar)
        case .year: result = yearSummary(entries, reference, calendar, range: .year, title: "Minutes per month")
        case .all: result = allSummary(entries, now, calendar)
        }

        result.periodTitle = periodTitle(range: range, periodsBack: back, reference: reference, now: now, calendar)
        guard back > 0 else { return result }

        // A past period has no "today": drop the current-bar marker, start on
        // its busiest bar, and word the comparison relative to that period.
        let buckets = result.buckets.map {
            HistoryBucket(
                id: $0.id, axisLabel: $0.axisLabel, caption: $0.caption, seconds: $0.seconds,
                isCurrent: false, completedCount: $0.completedCount
            )
        }
        let busiest = buckets.max { $0.seconds < $1.seconds }
        let before = HistoryComparison(
            periodName: range == .week ? "prior week" : "prior month",
            countDelta: result.comparison?.countDelta ?? 0,
            secondsDelta: result.comparison?.secondsDelta ?? 0
        )
        return HistorySummary(
            range: result.range,
            workoutCount: result.workoutCount,
            totalSeconds: result.totalSeconds,
            chartTitle: result.chartTitle,
            buckets: buckets,
            comparison: result.comparison == nil ? nil : before,
            defaultSelection: (busiest?.seconds ?? 0) > 0 ? busiest!.id : result.defaultSelection,
            periodTitle: result.periodTitle
        )
    }

    /// How many periods the user can step back before running out of history:
    /// the distance from the earliest logged workout to the current period.
    static func maxPeriodsBack(
        range: HistoryRange,
        entries: [HistoryEntry],
        now: Date = .now,
        calendar: Calendar = .current
    ) -> Int {
        guard range != .all, let earliest = entries.map(\.date).min() else { return 0 }
        let distance: Int?
        switch range {
        case .week:
            let days = calendar.dateComponents(
                [.day], from: weekStart(containing: earliest, calendar), to: weekStart(containing: now, calendar)
            ).day
            distance = days.map { Int((Double($0) / 7).rounded()) }
        case .month:
            distance = calendar.dateComponents(
                [.month], from: monthStart(of: earliest, calendar), to: monthStart(of: now, calendar)
            ).month
        case .year:
            distance = calendar.component(.year, from: now) - calendar.component(.year, from: earliest)
        case .all:
            distance = 0
        }
        return max(0, distance ?? 0)
    }

    private static func shifted(_ date: Date, range: HistoryRange, periods: Int, _ calendar: Calendar) -> Date {
        let component: Calendar.Component
        let value: Int
        switch range {
        case .week: (component, value) = (.day, -7 * periods)
        case .month: (component, value) = (.month, -periods)
        case .year, .all: (component, value) = (.year, -periods)
        }
        return calendar.date(byAdding: component, value: value, to: date) ?? date
    }

    private static func monthStart(of date: Date, _ calendar: Calendar) -> Date {
        calendar.dateInterval(of: .month, for: date)?.start ?? date
    }

    private static func periodTitle(
        range: HistoryRange,
        periodsBack: Int,
        reference: Date,
        now: Date,
        _ calendar: Calendar
    ) -> String {
        let thisYear = calendar.component(.year, from: now)
        switch range {
        case .week:
            if periodsBack == 0 { return "This week" }
            if periodsBack == 1 { return "Last week" }
            let start = weekStart(containing: reference, calendar)
            let end = calendar.date(byAdding: .day, value: 6, to: start) ?? start
            let sameMonth = calendar.component(.month, from: start) == calendar.component(.month, from: end)
            // Format in the calendar's own time zone so a week boundary never
            // renders as the neighbouring day.
            func style() -> Date.FormatStyle { Date.FormatStyle(calendar: calendar, timeZone: calendar.timeZone) }
            let startText = start.formatted(style().month(.abbreviated).day())
            let endText = end.formatted(sameMonth ? style().day() : style().month(.abbreviated).day())
            let yearText = calendar.component(.year, from: end) == thisYear ? "" : ", \(calendar.component(.year, from: end))"
            return "\(startText) – \(endText)\(yearText)"
        case .month:
            if periodsBack == 0 { return "This month" }
            if periodsBack == 1 { return "Last month" }
            let name = calendar.monthSymbols[calendar.component(.month, from: reference) - 1]
            let year = calendar.component(.year, from: reference)
            return year == thisYear ? name : "\(name) \(year)"
        case .year:
            if periodsBack == 0 { return "This year" }
            if periodsBack == 1 { return "Last year" }
            return String(calendar.component(.year, from: reference))
        case .all:
            return "All time"
        }
    }

    // MARK: Week

    private static func weekSummary(_ entries: [HistoryEntry], _ now: Date, _ calendar: Calendar) -> HistorySummary {
        let start = weekStart(containing: now, calendar)
        let end = calendar.date(byAdding: .day, value: 7, to: start) ?? start
        let inWeek = entries.filter { $0.date >= start && $0.date < end }

        var seconds = [TimeInterval](repeating: 0, count: 7)
        var completed = [Int](repeating: 0, count: 7)
        for entry in inWeek {
            let day = calendar.dateComponents([.day], from: start, to: calendar.startOfDay(for: entry.date)).day ?? 0
            let index = min(max(day, 0), 6)
            seconds[index] += entry.seconds
            if entry.completed { completed[index] += 1 }
        }

        let letters = calendar.veryShortWeekdaySymbols
        let names = calendar.shortWeekdaySymbols
        let buckets: [HistoryBucket] = (0..<7).map { offset in
            let day = calendar.date(byAdding: .day, value: offset, to: start) ?? start
            let symbolIndex = calendar.component(.weekday, from: day) - 1
            return HistoryBucket(
                id: offset,
                axisLabel: letters[symbolIndex],
                caption: names[symbolIndex],
                seconds: seconds[offset],
                isCurrent: calendar.isDate(day, inSameDayAs: now),
                completedCount: completed[offset]
            )
        }

        let previousStart = calendar.date(byAdding: .day, value: -7, to: start) ?? start
        let previous = entries.filter { $0.date >= previousStart && $0.date < start }

        return HistorySummary(
            range: .week,
            workoutCount: inWeek.count,
            totalSeconds: inWeek.reduce(0) { $0 + $1.seconds },
            chartTitle: "Minutes per day",
            buckets: buckets,
            comparison: comparison(current: inWeek, previous: previous, periodName: "last week"),
            defaultSelection: buckets.firstIndex(where: \.isCurrent) ?? 0
        )
    }

    private static func weekStart(containing date: Date, _ calendar: Calendar) -> Date {
        let day = calendar.startOfDay(for: date)
        let weekday = calendar.component(.weekday, from: day)
        let daysBack = (weekday - calendar.firstWeekday + 7) % 7
        return calendar.date(byAdding: .day, value: -daysBack, to: day) ?? day
    }

    // MARK: Month

    /// Weeks of a month are fixed blocks of days — 1–7, 8–14, 15–21, and
    /// everything from the 22nd on — so there are always exactly four bars.
    private static func monthWeekIndex(forDayOfMonth day: Int) -> Int {
        min((day - 1) / 7, 3)
    }

    private static func monthSummary(_ entries: [HistoryEntry], _ now: Date, _ calendar: Calendar) -> HistorySummary {
        let interval = calendar.dateInterval(of: .month, for: now) ?? DateInterval(start: now, duration: 0)
        let inMonth = entries.filter { $0.date >= interval.start && $0.date < interval.end }

        var seconds = [TimeInterval](repeating: 0, count: 4)
        for entry in inMonth {
            seconds[monthWeekIndex(forDayOfMonth: calendar.component(.day, from: entry.date))] += entry.seconds
        }

        let currentWeek = monthWeekIndex(forDayOfMonth: calendar.component(.day, from: now))
        let buckets = (0..<4).map { index in
            HistoryBucket(
                id: index,
                axisLabel: "W\(index + 1)",
                caption: "Week \(index + 1)",
                seconds: seconds[index],
                isCurrent: index == currentWeek
            )
        }

        let previousStart = calendar.date(byAdding: .month, value: -1, to: interval.start) ?? interval.start
        let previous = entries.filter { $0.date >= previousStart && $0.date < interval.start }

        return HistorySummary(
            range: .month,
            workoutCount: inMonth.count,
            totalSeconds: inMonth.reduce(0) { $0 + $1.seconds },
            chartTitle: "Minutes per week",
            buckets: buckets,
            comparison: comparison(current: inMonth, previous: previous, periodName: "last month"),
            defaultSelection: currentWeek
        )
    }

    // MARK: Year / All

    private static func yearSummary(
        _ entries: [HistoryEntry],
        _ now: Date,
        _ calendar: Calendar,
        range: HistoryRange,
        title: String
    ) -> HistorySummary {
        let interval = calendar.dateInterval(of: .year, for: now) ?? DateInterval(start: now, duration: 0)
        let inYear = entries.filter { $0.date >= interval.start && $0.date < interval.end }

        var seconds = [TimeInterval](repeating: 0, count: 12)
        for entry in inYear {
            seconds[calendar.component(.month, from: entry.date) - 1] += entry.seconds
        }

        let letters = calendar.veryShortMonthSymbols
        let names = calendar.shortMonthSymbols
        let currentMonth = calendar.component(.month, from: now) - 1
        let buckets = (0..<12).map { index in
            HistoryBucket(
                id: index,
                axisLabel: letters[index],
                caption: names[index],
                seconds: seconds[index],
                isCurrent: index == currentMonth
            )
        }

        return HistorySummary(
            range: range,
            workoutCount: inYear.count,
            totalSeconds: inYear.reduce(0) { $0 + $1.seconds },
            chartTitle: title,
            buckets: buckets,
            comparison: nil,
            defaultSelection: currentMonth
        )
    }

    /// One bar per calendar year, from the first logged workout to now. While
    /// everything is still within the current year, a single fat bar would say
    /// nothing, so it falls back to the same monthly bars as Year.
    private static func allSummary(_ entries: [HistoryEntry], _ now: Date, _ calendar: Calendar) -> HistorySummary {
        let currentYear = calendar.component(.year, from: now)
        let firstYear = entries.map { calendar.component(.year, from: $0.date) }.min() ?? currentYear
        guard firstYear < currentYear else {
            let year = yearSummary(entries, now, calendar, range: .all, title: "Minutes per month")
            // "All" also counts anything dated after today, which Year would not.
            let afterYear = entries.filter { calendar.component(.year, from: $0.date) > currentYear }
            guard !afterYear.isEmpty else { return year }
            return HistorySummary(
                range: .all,
                workoutCount: year.workoutCount + afterYear.count,
                totalSeconds: year.totalSeconds + afterYear.reduce(0) { $0 + $1.seconds },
                chartTitle: year.chartTitle,
                buckets: year.buckets,
                comparison: nil,
                defaultSelection: year.defaultSelection
            )
        }

        let lastYear = max(currentYear, entries.map { calendar.component(.year, from: $0.date) }.max() ?? currentYear)
        let years = Array(firstYear...lastYear)
        var seconds = [Int: TimeInterval]()
        for entry in entries {
            seconds[calendar.component(.year, from: entry.date), default: 0] += entry.seconds
        }

        let buckets = years.enumerated().map { index, year in
            HistoryBucket(
                id: index,
                axisLabel: years.count > 6 ? "’" + String(format: "%02d", year % 100) : String(year),
                caption: String(year),
                seconds: seconds[year] ?? 0,
                isCurrent: year == currentYear
            )
        }

        return HistorySummary(
            range: .all,
            workoutCount: entries.count,
            totalSeconds: entries.reduce(0) { $0 + $1.seconds },
            chartTitle: "Minutes per year",
            buckets: buckets,
            comparison: nil,
            defaultSelection: buckets.firstIndex(where: \.isCurrent) ?? max(buckets.count - 1, 0)
        )
    }

    // MARK: Comparison

    private static func comparison(
        current: [HistoryEntry],
        previous: [HistoryEntry],
        periodName: String
    ) -> HistoryComparison? {
        guard !previous.isEmpty else { return nil }
        return HistoryComparison(
            periodName: periodName,
            countDelta: current.count - previous.count,
            secondsDelta: current.reduce(0) { $0 + $1.seconds } - previous.reduce(0) { $0 + $1.seconds }
        )
    }
}

// MARK: - Formatting

enum HistoryFormat {
    /// Whole minutes, rounded to the nearest.
    static func wholeMinutes(_ seconds: TimeInterval) -> Int {
        Int((seconds / 60).rounded())
    }

    /// "42 min" or "1h 55m".
    static func duration(_ seconds: TimeInterval) -> String {
        let minutes = wholeMinutes(seconds)
        guard minutes >= 60 else { return "\(minutes) min" }
        return "\(minutes / 60)h \(minutes % 60)m"
    }

    /// "Today", "Yesterday", a weekday for the rest of the past week, or a
    /// short date ("Dec 14", plus the year when it isn't this one).
    static func dayLabel(for date: Date, now: Date = .now, calendar: Calendar = .current) -> String {
        if calendar.isDate(date, inSameDayAs: now) { return "Today" }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now),
           calendar.isDate(date, inSameDayAs: yesterday) { return "Yesterday" }

        let daysAgo = calendar.dateComponents(
            [.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: now)
        ).day ?? 0
        if daysAgo > 0, daysAgo < 7 {
            return calendar.shortWeekdaySymbols[calendar.component(.weekday, from: date) - 1]
        }

        let sameYear = calendar.component(.year, from: date) == calendar.component(.year, from: now)
        return date.formatted(sameYear
            ? .dateTime.month(.abbreviated).day()
            : .dateTime.month(.abbreviated).day().year())
    }

    /// "today" / "yesterday" / "3 days ago" / "Dec 14" — for finishing a
    /// sentence like "8 rounds · 20m · yesterday".
    static func lastDoneShort(for date: Date, now: Date = .now, calendar: Calendar = .current) -> String {
        if calendar.isDate(date, inSameDayAs: now) { return "today" }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now),
           calendar.isDate(date, inSameDayAs: yesterday) { return "yesterday" }

        let daysAgo = calendar.dateComponents(
            [.day], from: calendar.startOfDay(for: date), to: calendar.startOfDay(for: now)
        ).day ?? 0
        if daysAgo > 0, daysAgo < 7 { return "\(daysAgo) days ago" }

        let sameYear = calendar.component(.year, from: date) == calendar.component(.year, from: now)
        return date.formatted(sameYear
            ? .dateTime.month(.abbreviated).day()
            : .dateTime.month(.abbreviated).day().year())
    }
}
