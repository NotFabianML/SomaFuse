import Foundation

public struct ProfileRevisionID: Hashable, Sendable, Codable {
    public let rawValue: UUID

    public init(_ rawValue: UUID = UUID()) {
        self.rawValue = rawValue
    }
}

public struct ProfileInputs: Hashable, Sendable, Codable {
    public let heightCentimeters: Double?

    public init(heightCentimeters: Double? = nil) throws {
        if let heightCentimeters {
            guard heightCentimeters.isFinite, heightCentimeters > 0 else { throw CoreError.nonPositiveHeight }
        }
        self.heightCentimeters = heightCentimeters
    }

    private enum CodingKeys: String, CodingKey { case heightCentimeters }

    public init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        try self.init(heightCentimeters: container.decodeIfPresent(Double.self, forKey: .heightCentimeters))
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
