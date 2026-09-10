//
//  AppSettingsKeys.swift
//  Free Workout Interval Timer
//

import Foundation

enum AppSettingsKeys {
    static let keepScreenAwake = "keepScreenAwake"
    static let hapticsEnabled = "hapticsEnabled"
    static let warmupDuration = "warmupDuration"
    static let cueVolume = "cueVolume"
}

enum AppSettingsDefaults {
    static let warmupDuration: TimeInterval = 5
    static let cueVolume: Double = 0.8
}
