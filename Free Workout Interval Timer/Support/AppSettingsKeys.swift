//
//  AppSettingsKeys.swift
//  Free Workout Interval Timer
//

import Foundation

enum AppSettingsKeys {
    static let keepScreenAwake = "keepScreenAwake"
    static let hapticsEnabled = "hapticsEnabled"
    static let warmupDuration = "warmupDuration"
    static let cooldownDuration = "cooldownDuration"
    static let cueVolume = "cueVolume"
    static let voiceAnnouncementsEnabled = "voiceAnnouncementsEnabled"
    static let voiceIdentifier = "voiceIdentifier"
    static let announceBeforeCountdown = "announceBeforeCountdown"
    static let hasSeededDefaultWorkouts = "hasSeededDefaultWorkouts"
    static let completedWorkoutCount = "completedWorkoutCount"
}

enum AppSettingsDefaults {
    static let warmupDuration: TimeInterval = 5
    static let cooldownDuration: TimeInterval = 0
    static let cueVolume: Double = 0.8
    static let voiceAnnouncementsEnabled: Bool = true
    static let voiceIdentifier: String = ""
    static let announceBeforeCountdown: Bool = false
}
