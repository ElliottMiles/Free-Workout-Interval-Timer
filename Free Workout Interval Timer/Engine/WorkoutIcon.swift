//
//  WorkoutIcon.swift
//  Free Workout Interval Timer
//
//  Picks the SF Symbol shown for a workout on Home. A workout can have an icon
//  chosen by hand; otherwise one is guessed from the words in its name (then
//  its exercise names), falling back to a flame. Pure logic, no UI.
//

import Foundation

struct WorkoutIconChoice: Identifiable, Equatable {
    let symbol: String
    /// Spoken by VoiceOver in the picker.
    let label: String
    var id: String { symbol }
}

enum WorkoutIcon {
    /// Used when nothing matches.
    static let fallback = "flame.fill"

    /// What the picker offers, in display order.
    static let choices: [WorkoutIconChoice] = [
        WorkoutIconChoice(symbol: "flame.fill", label: "Flame"),
        WorkoutIconChoice(symbol: "bolt.fill", label: "Bolt"),
        WorkoutIconChoice(symbol: "figure.highintensity.intervaltraining", label: "Intervals"),
        WorkoutIconChoice(symbol: "figure.run", label: "Running"),
        WorkoutIconChoice(symbol: "figure.core.training", label: "Core"),
        WorkoutIconChoice(symbol: "figure.strengthtraining.traditional", label: "Strength"),
        WorkoutIconChoice(symbol: "dumbbell.fill", label: "Dumbbell"),
        WorkoutIconChoice(symbol: "figure.flexibility", label: "Stretching"),
        WorkoutIconChoice(symbol: "figure.yoga", label: "Yoga"),
        WorkoutIconChoice(symbol: "figure.mind.and.body", label: "Mind and body"),
        WorkoutIconChoice(symbol: "figure.boxing", label: "Boxing"),
        WorkoutIconChoice(symbol: "figure.kickboxing", label: "Kickboxing"),
        WorkoutIconChoice(symbol: "figure.jumprope", label: "Jump rope"),
        WorkoutIconChoice(symbol: "figure.outdoor.cycle", label: "Cycling"),
        WorkoutIconChoice(symbol: "figure.rower", label: "Rowing"),
        WorkoutIconChoice(symbol: "figure.stairs", label: "Stairs"),
        WorkoutIconChoice(symbol: "figure.walk", label: "Walking"),
        WorkoutIconChoice(symbol: "heart.fill", label: "Heart"),
        WorkoutIconChoice(symbol: "timer", label: "Timer"),
        WorkoutIconChoice(symbol: "figure.cooldown", label: "Cooldown"),
    ]

    /// Words that point to an icon. Earlier rows win when a name matches
    /// several, so "Sprint Intervals" is a run, not generic intervals.
    /// A keyword of 4+ letters also matches longer words that start with it
    /// ("jump" → "jumping"); shorter ones must match exactly.
    private static let rules: [(symbol: String, keywords: [String])] = [
        ("figure.flexibility", ["stretch", "mobility", "flexibility", "cooldown"]),
        ("figure.yoga", ["yoga", "pilates"]),
        ("figure.mind.and.body", ["meditat", "mindful", "breath", "relax"]),
        ("figure.run", ["sprint", "run", "running", "jog", "cardio", "treadmill"]),
        ("figure.core.training", ["ab", "abs", "core", "plank", "crunch", "situp"]),
        ("figure.boxing", ["box", "boxing", "boxer", "punch"]),
        ("figure.kickboxing", ["kick", "mma", "muay"]),
        ("figure.jumprope", ["jump", "rope", "skip"]),
        ("figure.outdoor.cycle", ["bike", "cycle", "cycling", "spin"]),
        ("figure.rower", ["row", "rowing", "rower"]),
        ("figure.stairs", ["stair", "stairs", "climb"]),
        ("figure.walk", ["walk", "hike", "hiking"]),
        ("dumbbell.fill", ["dumbbell", "dumbbells", "kettlebell"]),
        ("figure.strengthtraining.traditional", [
            "strength", "weights", "lift", "lifting", "arm", "arms", "bicep", "biceps", "tricep", "triceps",
            "chest", "shoulder", "shoulders", "push", "pull", "upper", "leg", "legs", "squat", "lunge",
            "glute", "glutes", "lower", "deadlift",
        ]),
        ("figure.highintensity.intervaltraining", ["tabata", "hiit", "emom", "amrap", "interval", "intervals", "circuit"]),
    ]

    /// The symbol to show: the user's choice if they made a valid one,
    /// otherwise the best guess from the names.
    static func symbol(custom: String?, name: String, exerciseNames: [String]) -> String {
        if let custom, choices.contains(where: { $0.symbol == custom }) {
            return custom
        }
        return automaticSymbol(name: name, exerciseNames: exerciseNames)
    }

    /// Looks at the workout's name first, then its exercises.
    static func automaticSymbol(name: String, exerciseNames: [String]) -> String {
        if let symbol = match(in: words(of: name)) { return symbol }
        if let symbol = match(in: exerciseNames.flatMap(words(of:))) { return symbol }
        return fallback
    }

    private static func match(in words: [String]) -> String? {
        guard !words.isEmpty else { return nil }
        for rule in rules {
            for keyword in rule.keywords where words.contains(where: { matches($0, keyword) }) {
                return rule.symbol
            }
        }
        return nil
    }

    private static func matches(_ word: String, _ keyword: String) -> Bool {
        word == keyword || (keyword.count >= 4 && word.hasPrefix(keyword))
    }

    private static func words(of text: String) -> [String] {
        text.lowercased()
            .components(separatedBy: CharacterSet.letters.inverted)
            .filter { !$0.isEmpty }
    }
}
