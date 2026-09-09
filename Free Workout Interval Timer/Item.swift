//
//  Item.swift
//  Free Workout Interval Timer
//
//  Created by Agent Sandbox on 9/9/26.
//

import Foundation
import SwiftData

@Model
final class Item {
    var timestamp: Date
    
    init(timestamp: Date) {
        self.timestamp = timestamp
    }
}
