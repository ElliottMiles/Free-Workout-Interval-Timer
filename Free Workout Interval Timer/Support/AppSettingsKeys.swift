//
//  AppSettingsKeys.swift
//  Free Workout Interval Timer
//

import Foundation

enum AppSettingsKeys {
    static let keepScreenAwake = "keepScreenAwake"
    static let hapticsEnabled = "hapticsEnabled"
    static let warmupDuration = "warmupDuration"
}

enum AppSettingsDefaults {
    static let warmupDuration: TimeInterval = 5
}
