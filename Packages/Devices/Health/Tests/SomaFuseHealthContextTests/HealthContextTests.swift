import Foundation
import Testing
@testable import SomaFuseHealthContext

private func id(_ n: Int) -> UUID {
    UUID(uuidString: String(format: "00000000-0000-0000-0000-%012d", n))!
}

private func at(_ iso: String) -> Date {
    ISO8601DateFormatter().date(from: iso)!
}

private func sleep(_ n: Int, _ start: String, _ end: String, source: String = "watch", zone: TimeZone? = nil) -> HealthSample {
    HealthSample(id: id(n), kind: .sleep, start: at(start), end: at(end), sourceBundleIdentifier: source, timeZone: zone)
}

private func workout(_ n: Int, _ start: String, _ end: String, source: String = "watch") -> HealthSample {
    HealthSample(id: id(n), kind: .workout, start: at(start), end: at(end), sourceBundleIdentifier: source)
}

private let utc = TimeZone(identifier: "UTC")!
private let weighIn = at("2024-01-10T08:00:00Z")

private func query(
    allowed: Set<String>? = nil,
    excluded: Set<String> = [],
    weighIn: Date = weighIn,
    zone: TimeZone = utc
) -> HealthContextQuery {
    HealthContextQuery(weighIn: weighIn, deviceTimeZone: zone, allowedSources: allowed, excludedSources: excluded)
}

@Suite struct HealthContextTests {
    @Test func emptyStaysUnavailable() {
        let context = HealthContextBuilder.build(samples: [], query: query())
        #expect(context == HealthContext(lastWorkoutEnd: nil, sleep: .unavailable(.noData)))
    }

    @Test func overlappingSleepIsMergedWithoutDoubleCounting() {
        let samples = [
            sleep(1, "2024-01-09T23:00:00Z", "2024-01-10T03:00:00Z"),
            sleep(2, "2024-01-10T02:00:00Z", "2024-01-10T06:00:00Z", source: "phone"),
            sleep(3, "2024-01-10T06:30:00Z", "2024-01-10T07:00:00Z")
        ]
        let context = HealthContextBuilder.build(samples: samples, query: query())
        #expect(context.sleep == .available(duration: 7.5 * 3600))
    }

    @Test func sourceFilteringAndSelfImportExclusion() {
        let samples = [
            workout(1, "2024-01-09T17:00:00Z", "2024-01-09T18:00:00Z", source: "app.self"),
            workout(2, "2024-01-09T19:00:00Z", "2024-01-09T20:00:00Z", source: "other"),
            workout(3, "2024-01-09T21:00:00Z", "2024-01-09T22:00:00Z", source: "watch")
        ]
        let excluded = HealthContextBuilder.build(samples: samples, query: query(excluded: ["app.self"]))
        #expect(excluded.lastWorkoutEnd == at("2024-01-09T22:00:00Z"))
        let allowed = HealthContextBuilder.build(samples: samples, query: query(allowed: ["other", "app.self"], excluded: ["app.self"]))
        #expect(allowed.lastWorkoutEnd == at("2024-01-09T20:00:00Z"))
    }

    @Test func deletionDeltaRemovesSample() {
        let samples = [
            workout(1, "2024-01-09T17:00:00Z", "2024-01-09T18:00:00Z"),
            workout(2, "2024-01-09T19:00:00Z", "2024-01-09T20:00:00Z")
        ]
        let delta = HealthSampleDelta(deleted: [id(2)])
        let context = HealthContextBuilder.build(samples: samples, delta: delta, query: query())
        #expect(context.lastWorkoutEnd == at("2024-01-09T18:00:00Z"))
    }

    @Test func delayedSampleChangesResult() {
        let early = [sleep(1, "2024-01-10T00:00:00Z", "2024-01-10T04:00:00Z")]
        let before = HealthContextBuilder.build(samples: early, query: query())
        let delta = HealthSampleDelta(added: [sleep(2, "2024-01-10T04:00:00Z", "2024-01-10T07:00:00Z")])
        let after = HealthContextBuilder.build(samples: early, delta: delta, query: query())
        #expect(before.sleep == .available(duration: 4 * 3600))
        #expect(after.sleep == .available(duration: 7 * 3600))
    }

    @Test func nightBoundaryFollowsSampleTimeZone() {
        let device = TimeZone(identifier: "America/Los_Angeles")!
        let tokyo = TimeZone(identifier: "Asia/Tokyo")!
        let evening = at("2024-01-11T04:00:00Z")
        let abroad = sleep(1, "2024-01-09T15:00:00Z", "2024-01-09T22:00:00Z", zone: tokyo)
        let tagged = HealthContextBuilder.build(samples: [abroad], query: query(weighIn: evening, zone: device))
        #expect(tagged.sleep == .available(duration: 7 * 3600))
        let untagged = sleep(1, "2024-01-09T15:00:00Z", "2024-01-09T22:00:00Z")
        let fallback = HealthContextBuilder.build(samples: [untagged], query: query(weighIn: evening, zone: device))
        #expect(fallback.sleep == .unavailable(.noData))
    }

    @Test func batchedFlagsIncludeWorkoutEndingAtWindowEdge() {
        let edge = HealthContextBuilder.workoutFlags(
            weighIns: [(id: id(1), at: weighIn), (id: id(2), at: weighIn)],
            workouts: [workout(10, "2024-01-09T07:00:00Z", "2024-01-09T08:00:00Z")],
            deviceTimeZone: utc
        )
        #expect(edge == [id(1), id(2)])
    }

    @Test func batchedFlagsIgnoreWorkoutAfterWeighInAndBeyondWindow() {
        let outside = HealthContextBuilder.workoutFlags(
            weighIns: [(id: id(1), at: weighIn)],
            workouts: [
                workout(11, "2024-01-09T06:00:00Z", "2024-01-09T07:59:59Z"),
                workout(12, "2024-01-10T08:30:00Z", "2024-01-10T09:00:00Z")
            ],
            deviceTimeZone: utc
        )
        #expect(outside.isEmpty)
    }

    @Test func shortSleepFlagsMarkOnlyNightsBelowThreshold() {
        let sleeps = [
            sleep(1, "2024-01-09T23:00:00Z", "2024-01-10T04:00:00Z"),
            sleep(2, "2024-01-11T00:00:00Z", "2024-01-11T08:00:00Z")
        ]
        let flags = HealthContextBuilder.shortSleepFlags(
            weighIns: [
                (id: id(1), at: weighIn),
                (id: id(2), at: at("2024-01-11T09:00:00Z")),
                (id: id(3), at: at("2024-01-15T09:00:00Z"))
            ],
            sleeps: sleeps,
            deviceTimeZone: utc
        )
        #expect(flags == [id(1)])
    }

    @Test func sleepNightsAreKeyedByWakeDayAndSkipExcludedSources() {
        let nights = HealthContextBuilder.sleepNights(
            sleeps: [
                sleep(1, "2024-01-09T22:00:00Z", "2024-01-10T06:00:00Z"),
                sleep(2, "2024-01-10T22:00:00Z", "2024-01-11T04:00:00Z"),
                sleep(3, "2024-01-10T22:00:00Z", "2024-01-11T07:00:00Z", source: "own")
            ],
            deviceTimeZone: utc,
            excludedSources: ["own"]
        )
        #expect(nights == [
            DailyValue(day: at("2024-01-10T00:00:00Z"), value: 8 * 3600),
            DailyValue(day: at("2024-01-11T00:00:00Z"), value: 6 * 3600)
        ])
    }

    @Test func sleepNightsGroupAndMergeOverlapsPerNight() {
        let nights = HealthContextBuilder.sleepNights(
            sleeps: [
                sleep(1, "2024-01-10T23:00:00Z", "2024-01-11T03:00:00Z"),
                sleep(2, "2024-01-09T22:00:00Z", "2024-01-10T02:00:00Z"),
                sleep(3, "2024-01-11T02:00:00Z", "2024-01-11T06:00:00Z"),
                sleep(4, "2024-01-11T07:00:00Z", "2024-01-11T08:00:00Z")
            ],
            deviceTimeZone: utc
        )
        #expect(nights == [
            DailyValue(day: at("2024-01-10T00:00:00Z"), value: 4 * 3600),
            DailyValue(day: at("2024-01-11T00:00:00Z"), value: 8 * 3600)
        ])
    }

    @Test func latestSampleWinsPerNight() {
        let values = HealthContextBuilder.latestValuePerNight(
            [
                QuantitySample(date: at("2024-01-11T04:00:00Z"), value: 35.1, start: at("2024-01-11T01:00:00Z")),
                QuantitySample(date: at("2024-01-11T06:00:00Z"), value: 35.6, start: at("2024-01-11T05:00:00Z")),
                QuantitySample(date: at("2024-01-11T03:00:00Z"), value: 34.0, start: at("2024-01-11T02:00:00Z")),
                QuantitySample(date: at("2024-01-12T06:00:00Z"), value: 35.0, start: at("2024-01-12T05:00:00Z"))
            ],
            deviceTimeZone: utc
        )
        #expect(values == [
            DailyValue(day: at("2024-01-11T00:00:00Z"), value: 35.6),
            DailyValue(day: at("2024-01-12T00:00:00Z"), value: 35.0)
        ])
    }
}
