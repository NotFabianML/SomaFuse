import Foundation

public struct VO2MaxSample: Hashable, Sendable {
    public let date: Date
    public let millilitersPerKilogramPerMinute: Double
    public let sourceIdentifier: String?

    public init(date: Date, millilitersPerKilogramPerMinute: Double, sourceIdentifier: String? = nil) {
        self.date = date
        self.millilitersPerKilogramPerMinute = millilitersPerKilogramPerMinute
        self.sourceIdentifier = sourceIdentifier
    }
}

public struct FFMNormalizedVO2Max: Hashable, Sendable {
    public static let version = "vo2max-per-ffm-1"

    public let sample: VO2MaxSample
    public let sampleAgeDays: Int
    public let millilitersPerKilogramFFMPerMinute: Double

    public var roundedMillilitersPerKilogramFFMPerMinute: Double {
        (millilitersPerKilogramFFMPerMinute * 10).rounded() / 10
    }

    public static func make(
        samples: [VO2MaxSample],
        weighIn: Date,
        weightKilograms: Double?,
        fatFreeMassKilograms: Double?,
        calendar: Calendar,
        excludedSources: Set<String> = [],
        asOf: Date? = nil
    ) -> Self? {
        guard let weightKilograms, weightKilograms.isFinite, weightKilograms > 0,
              let fatFreeMassKilograms, fatFreeMassKilograms.isFinite,
              fatFreeMassKilograms > 0, fatFreeMassKilograms <= weightKilograms,
              weighIn.timeIntervalSinceReferenceDate.isFinite,
              let earliest = calendar.date(byAdding: .day, value: -14, to: weighIn),
              let latest = calendar.date(byAdding: .day, value: 14, to: weighIn) else { return nil }

        let sample = samples.filter {
            $0.date >= earliest && $0.date <= min(latest, asOf ?? latest)
                && $0.millilitersPerKilogramPerMinute.isFinite
                && $0.millilitersPerKilogramPerMinute > 0
                && !($0.sourceIdentifier.map(excludedSources.contains) ?? false)
        }.min {
            let firstDistance = abs($0.date.timeIntervalSince(weighIn))
            let secondDistance = abs($1.date.timeIntervalSince(weighIn))
            return firstDistance == secondDistance ? $0.date < $1.date : firstDistance < secondDistance
        }
        guard let sample,
              let dayOffset = calendar.dateComponents(
                [.day], from: calendar.startOfDay(for: weighIn), to: calendar.startOfDay(for: sample.date)
              ).day else { return nil }

        let value = sample.millilitersPerKilogramPerMinute * (weightKilograms / fatFreeMassKilograms)
        guard (value * 10).isFinite else { return nil }
        return Self(
            sample: sample, sampleAgeDays: abs(dayOffset), millilitersPerKilogramFFMPerMinute: value
        )
    }
}
