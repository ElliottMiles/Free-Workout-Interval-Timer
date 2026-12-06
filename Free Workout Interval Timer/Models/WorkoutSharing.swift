//
//  WorkoutSharing.swift
//  Free Workout Interval Timer
//
//  Lets a workout be shared as a self-contained deep link: the receiving
//  device decodes the workout straight out of the URL and imports it, with
//  no file, account, database, or App Store link involved. A small static
//  site (see cloudflare-pages/) is hosted only so the link resolves as a
//  Universal Link and gets a usable Messages/Mail preview — it never stores
//  or even reads the workout data itself, which still rides entirely in the
//  URL.
//

import Foundation
import Compression

/// A workout's full, portable description — both the Structured and Custom
/// Intervals configurations, so the receiver gets an exact mirror and can
/// toggle modes themselves. Reminders are excluded: they're meaningless
/// without the sender's own schedule in mind.
struct SharedWorkoutPayload: Codable {
    /// Bumped only if this shape changes in a way older versions of the app
    /// can't safely read.
    static let currentFormatVersion = 1

    var formatVersion: Int = Self.currentFormatVersion

    var name: String
    var usesCustomIntervals: Bool

    var numberOfRounds: Int
    var numberOfSets: Int
    var workDuration: TimeInterval
    var restBetweenSets: TimeInterval
    var restBetweenRounds: TimeInterval
    var exerciseNames: [String]

    var customNumberOfRounds: Int
    var customRestBetweenRounds: TimeInterval
    var customIntervals: [SharedCustomInterval]
}

struct SharedCustomInterval: Codable {
    var kind: CustomIntervalKind
    var name: String
    var duration: TimeInterval
}

extension WorkoutDraft {
    var sharedPayload: SharedWorkoutPayload {
        SharedWorkoutPayload(
            name: trimmedName,
            usesCustomIntervals: usesCustomIntervals,
            numberOfRounds: numberOfRounds,
            numberOfSets: numberOfSets,
            workDuration: workDuration,
            restBetweenSets: restBetweenSets,
            restBetweenRounds: restBetweenRounds,
            exerciseNames: normalizedExerciseNames,
            customNumberOfRounds: customNumberOfRounds,
            customRestBetweenRounds: customRestBetweenRounds,
            customIntervals: normalizedCustomIntervals.map {
                SharedCustomInterval(kind: $0.kind, name: $0.name, duration: $0.duration)
            }
        )
    }

    /// Builds a draft from an imported payload, under `name` (already
    /// resolved by the caller to be unique among existing workouts).
    ///
    /// A shared link isn't signed or otherwise trusted — anyone could hand-
    /// craft one, and a corrupted link could decode to nonsense even by
    /// accident — so every numeric field is clamped to the same range the
    /// editor itself enforces, not just floored at a sane minimum. An
    /// unclamped duration in particular isn't just an odd-looking workout:
    /// converting an extreme `TimeInterval` to `Int` (as the list screen
    /// does to format it) traps and crashes, and it would do so on every
    /// launch thereafter since the bad workout is already saved by then.
    init(sharedPayload payload: SharedWorkoutPayload, name: String) {
        self = WorkoutDraft()
        self.name = name
        usesCustomIntervals = payload.usesCustomIntervals

        numberOfRounds = payload.numberOfRounds.clamped(to: WorkoutDraft.roundsRange)
        numberOfSets = payload.numberOfSets.clamped(to: WorkoutDraft.setsRange)
        workDuration = payload.workDuration.clamped(to: 0...1800)
        restBetweenSets = payload.restBetweenSets.clamped(to: 0...300)
        restBetweenRounds = payload.restBetweenRounds.clamped(to: 0...600)
        exerciseNames = payload.exerciseNames.isEmpty ? [""] : payload.exerciseNames
        syncExerciseNamesCount()

        customNumberOfRounds = payload.customNumberOfRounds.clamped(to: WorkoutDraft.roundsRange)
        customRestBetweenRounds = payload.customRestBetweenRounds.clamped(to: 0...600)
        // No editor range to mirror here (the list grows by tapping +, not a
        // stepper), but it still needs its own ceiling: round/set counts are
        // now bounded, but nothing else bounds how many interval entries a
        // crafted payload could contain, and that count multiplies with
        // customNumberOfRounds when segments are built.
        customIntervals = payload.customIntervals.prefix(200).map {
            CustomInterval(kind: $0.kind, name: $0.name, duration: $0.duration.clamped(to: 0...900))
        }
    }
}

private extension Comparable {
    func clamped(to range: ClosedRange<Self>) -> Self {
        min(max(self, range.lowerBound), range.upperBound)
    }
}

extension WorkoutPlan {
    var sharedPayload: SharedWorkoutPayload {
        SharedWorkoutPayload(
            name: name,
            usesCustomIntervals: usesCustomIntervals,
            numberOfRounds: orderedRounds.count,
            numberOfSets: orderedRounds.first?.sets.count ?? 1,
            workDuration: workDuration,
            restBetweenSets: restBetweenSetsDuration,
            restBetweenRounds: restBetweenRoundsDuration,
            exerciseNames: orderedRounds.first?.orderedSets.map(\.exerciseName) ?? [],
            customNumberOfRounds: customNumberOfRounds,
            customRestBetweenRounds: customRestBetweenRoundsDuration,
            customIntervals: orderedCustomIntervals.map {
                SharedCustomInterval(
                    kind: $0.kind == CustomIntervalKind.rest.rawValue ? .rest : .work,
                    name: $0.name,
                    duration: $0.duration
                )
            }
        )
    }
}

/// Builds and parses workout-import links: the whole workout rides inside
/// the URL itself (compact JSON, zlib-compressed, base64url-encoded), so
/// opening the link needs nothing but the app already being installed — no
/// account, no database, no App Store link.
///
/// The link shared is always the Universal Link (`https://<universalLink
/// Host>/import?workout=...`) — a real HTTPS URL gets a usable Messages/Mail
/// preview and, once accepted, opens straight into the app with no raw link
/// ever visible. The custom scheme is kept only as a fallback: the landing
/// page's "Open in App" button uses it for the case where Universal Links
/// haven't intercepted (app not installed yet, or iOS hasn't verified the
/// domain association yet).
enum WorkoutShareLink {
    static let scheme = "freeworkoutintervaltimer"
    static let host = "import"

    static let universalLinkHost = "workout-timer.elliottmiles.workers.dev"
    static let universalLinkPath = "/import"

    static let queryKey = "workout"

    /// A conservative safe ceiling for a shared link's total length. Some
    /// messaging apps mangle or truncate very long URLs; real workouts stay
    /// far below this even uncompressed, but an extreme Custom Intervals
    /// list (hundreds of named intervals) could plausibly exceed it.
    static let maxSafeLength = 2000

    enum ExportError: LocalizedError {
        case encodingFailed
        case tooLarge(characterCount: Int)

        var errorDescription: String? {
            switch self {
            case .encodingFailed:
                "This workout couldn't be turned into a shareable link."
            case .tooLarge(let characterCount):
                "This workout has too many exercises or intervals to share as a link (\(characterCount) characters — the safe limit is \(WorkoutShareLink.maxSafeLength)). Try shortening exercise names or reducing how many you have."
            }
        }
    }

    enum ImportError: LocalizedError {
        case notAnImportLink
        case missingPayload
        case tooLarge
        case invalidEncoding
        case unsupportedFormatVersion

        var errorDescription: String? {
            switch self {
            case .notAnImportLink:
                "That link isn't a workout import link."
            case .missingPayload:
                "That link is missing its workout data."
            case .tooLarge:
                "That link is too long to be a real shared workout."
            case .invalidEncoding:
                "That link's workout data couldn't be read."
            case .unsupportedFormatVersion:
                "That workout was shared from a newer version of the app. Update the app and try again."
            }
        }
    }

    /// Builds the shareable Universal Link, or throws an `ExportError` if
    /// the payload fails to encode (shouldn't happen for plain Codable
    /// data) or produces a link longer than `maxSafeLength`.
    static func url(for payload: SharedWorkoutPayload) throws -> URL {
        guard let data = try? JSONEncoder().encode(payload),
              let compressed = data.zlibCompressed() else {
            throw ExportError.encodingFailed
        }
        var components = URLComponents()
        components.scheme = "https"
        components.host = universalLinkHost
        components.path = universalLinkPath
        components.queryItems = [URLQueryItem(name: queryKey, value: compressed.base64URLEncodedString)]
        guard let url = components.url else {
            throw ExportError.encodingFailed
        }
        guard url.absoluteString.count <= maxSafeLength else {
            throw ExportError.tooLarge(characterCount: url.absoluteString.count)
        }
        return url
    }

    /// Same as `url(for:)`, as a `Result` instead of a throwing call — handy
    /// for a SwiftUI view that needs to show either a working `ShareLink` or
    /// a specific error, rather than catching at every call site.
    static func result(for payload: SharedWorkoutPayload) -> Result<URL, ExportError> {
        do {
            return .success(try url(for: payload))
        } catch let error as ExportError {
            return .failure(error)
        } catch {
            return .failure(.encodingFailed)
        }
    }

    /// Decodes a payload out of an incoming link — either the Universal
    /// Link above, or the `freeworkoutintervaltimer://` fallback scheme —
    /// or throws a specific, user-displayable `ImportError`.
    static func payload(from url: URL) throws -> SharedWorkoutPayload {
        let isUniversalLink = url.scheme == "https" && url.host == universalLinkHost && url.path == universalLinkPath
        let isCustomScheme = url.scheme == scheme && url.host == host
        guard isUniversalLink || isCustomScheme,
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            throw ImportError.notAnImportLink
        }
        // Mirrors the export-side check — this link didn't necessarily come
        // from our own Share button, so an absurdly long one (crafted to
        // force a large decompression) is rejected up front rather than
        // attempting to decode it.
        guard url.absoluteString.count <= maxSafeLength else {
            throw ImportError.tooLarge
        }
        guard let encoded = components.queryItems?.first(where: { $0.name == queryKey })?.value else {
            throw ImportError.missingPayload
        }
        guard let compressed = Data(base64URLEncoded: encoded), let data = compressed.zlibDecompressed() else {
            throw ImportError.invalidEncoding
        }
        guard let payload = try? JSONDecoder().decode(SharedWorkoutPayload.self, from: data) else {
            throw ImportError.invalidEncoding
        }
        guard payload.formatVersion <= SharedWorkoutPayload.currentFormatVersion else {
            throw ImportError.unsupportedFormatVersion
        }
        return payload
    }
}

private extension Data {
    /// URL-safe base64 (RFC 4648 §5): `+`/`/` swapped for `-`/`_`, padding
    /// dropped — drops straight into a URL query parameter with no further
    /// percent-encoding needed.
    var base64URLEncodedString: String {
        base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .trimmingCharacters(in: CharacterSet(charactersIn: "="))
    }

    init?(base64URLEncoded string: String) {
        var base64 = string
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        let paddingLength = (4 - base64.count % 4) % 4
        base64.append(String(repeating: "=", count: paddingLength))
        self.init(base64Encoded: base64)
    }

    /// zlib-compresses via the system Compression framework — JSON's
    /// repeated key names (`"kind"`, `"name"`, `"duration"` once per
    /// interval) compress very well, cutting a multi-exercise custom
    /// workout's link from several thousand characters down to a few
    /// hundred.
    func zlibCompressed() -> Data? {
        guard !isEmpty else { return self }
        return withUnsafeBytes { srcBuffer -> Data? in
            let dstCapacity = count + 128
            var dstBuffer = [UInt8](repeating: 0, count: dstCapacity)
            let size = compression_encode_buffer(
                &dstBuffer, dstCapacity,
                srcBuffer.bindMemory(to: UInt8.self).baseAddress!, count,
                nil, COMPRESSION_ZLIB
            )
            guard size > 0 else { return nil }
            return Data(dstBuffer[0..<size])
        }
    }

    /// Reverses `zlibCompressed()`. The decode buffer size isn't known in
    /// advance, so this starts generously (compressed data is tiny for a
    /// workout payload) and retries larger on truncation — bounded so a
    /// corrupt link fails fast rather than allocating without limit.
    func zlibDecompressed() -> Data? {
        guard !isEmpty else { return self }
        var capacity = Swift.max(count * 20, 4096)
        for _ in 0..<5 {
            let decoded: Data? = withUnsafeBytes { srcBuffer -> Data? in
                var dstBuffer = [UInt8](repeating: 0, count: capacity)
                let size = compression_decode_buffer(
                    &dstBuffer, capacity,
                    srcBuffer.bindMemory(to: UInt8.self).baseAddress!, count,
                    nil, COMPRESSION_ZLIB
                )
                guard size > 0, size < capacity else { return nil }
                return Data(dstBuffer[0..<size])
            }
            if let decoded { return decoded }
            capacity *= 8
        }
        return nil
    }
}
