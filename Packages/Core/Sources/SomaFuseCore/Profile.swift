import Foundation

public struct ProfileRevisionID: Hashable, Sendable, Codable {
    public let rawValue: UUID

    public init(_ rawValue: UUID = UUID()) {
        self.rawValue = rawValue
    }
}

public enum BiologicalSex: String, Hashable, Sendable, Codable, CaseIterable {
    case female
    case male
}

public struct ProfileInputs: Hashable, Sendable, Codable {
    public static let maximumAgeYears = 120

    public let heightCentimeters: Double?
    public let birthDate: Date?
    public let sex: BiologicalSex?

    public init(
        heightCentimeters: Double? = nil,
        birthDate: Date? = nil,
        sex: BiologicalSex? = nil,
        now: Date = .now
    ) throws {
        if let heightCentimeters {
            guard heightCentimeters.isFinite, heightCentimeters > 0 else { throw CoreError.nonPositiveHeight }
        }
        if let birthDate {
            guard birthDate <= now, Self.wholeYears(from: birthDate, to: now) <= Self.maximumAgeYears else {
                throw CoreError.invalidBirthDate
            }
        }
        self.heightCentimeters = heightCentimeters
        self.birthDate = birthDate
        self.sex = sex
    }

    public func ageYears(at date: Date) -> Int? {
        birthDate.flatMap { $0 <= date ? Self.wholeYears(from: $0, to: date) : nil }
    }

    private static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        return calendar
    }()

    private static let dayStyle = Date.ISO8601FormatStyle(timeZone: .gmt).year().month().day()

    private static func wholeYears(from start: Date, to end: Date) -> Int {
        calendar.dateComponents([.year], from: start, to: end).year ?? 0
    }

    private enum CodingKeys: String, CodingKey { case heightCentimeters, birthDate, sex }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let birthDate = try container.decodeIfPresent(String.self, forKey: .birthDate).map { text in
            guard let date = try? Self.dayStyle.parse(text) else {
                throw DecodingError.dataCorruptedError(forKey: .birthDate, in: container, debugDescription: "Expected yyyy-MM-dd")
            }
            return date
        }
        try self.init(
            heightCentimeters: container.decodeIfPresent(Double.self, forKey: .heightCentimeters),
            birthDate: birthDate,
            sex: container.decodeIfPresent(BiologicalSex.self, forKey: .sex)
        )
    }

    public func encode(to encoder: any Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encodeIfPresent(heightCentimeters, forKey: .heightCentimeters)
        try container.encodeIfPresent(birthDate.map { $0.formatted(Self.dayStyle) }, forKey: .birthDate)
        try container.encodeIfPresent(sex, forKey: .sex)
    }
}

public struct Profile: Hashable, Sendable, Codable {
    public let revision: ProfileRevisionID
    public let createdAt: Date
    public let inputs: ProfileInputs

    public init(revision: ProfileRevisionID, createdAt: Date, inputs: ProfileInputs) {
        self.revision = revision
        self.createdAt = createdAt
        self.inputs = inputs
    }
}
