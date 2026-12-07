//
//  AnnouncementScript.swift
//  Free Workout Interval Timer
//
//  Decides what the voice should say, and when there's nothing to say. Pure
//  like WorkoutBlueprint — no speech or timing code.
//
//  With "announce before countdown" off, each segment's title is spoken as it
//  starts. With it on, the next segment is also named shortly before a work
//  set ends, and a rest names the exercise that follows it, so the whole rest
//  can be used to set up.
//

import Foundation

enum AnnouncementScript {
    /// What to say as the segment at `index` begins, however it was reached.
    static func onStart(of index: Int, in segments: [WorkoutSegment], beforeCountdown: Bool) -> String? {
        guard segments.indices.contains(index) else { return nil }
        let segment = segments[index]

        // Exercises and the cooldown are only ever called by name. So is a
        // rest with nothing after it.
        guard beforeCountdown,
              isBreak(segment),
              let upNext = segments.dropFirst(index + 1).first(where: { !isBreak($0) })
        else { return segment.title }

        if segment.isWarmup { return "\(segment.title), then \(upNext.title)" }
        if upNext.isCooldown { return "Next, \(upNext.title)" }
        return "Next Workout, \(upNext.title)"
    }

    /// What to say shortly before the segment at `index` ends. Always nil
    /// when "announce before countdown" is off, during a rest or the warmup
    /// (what follows was announced as it began), and in the last segment.
    static func beforeEnd(of index: Int, in segments: [WorkoutSegment], beforeCountdown: Bool) -> String? {
        guard beforeCountdown,
              segments.indices.contains(index),
              segments.indices.contains(index + 1),
              !isBreak(segments[index]) else { return nil }

        return "Next, \(segments[index + 1].title)"
    }

    /// Rests and the warmup. The cooldown shares the rest phase but counts as
    /// something to be announced in its own right.
    private static func isBreak(_ segment: WorkoutSegment) -> Bool {
        segment.phase == .rest && !segment.isCooldown
    }
}
