import Foundation

public protocol WeightExportPersistence: Sendable {
    func load() throws -> Data?
    func save(_ data: Data) throws
    func clear() throws
}

struct WeightExportState: Codable, Equatable {
    var pending: [String: WeightWrite] = [:]
    var written: [String: WrittenSample] = [:]
    var pendingDeletes: Set<String> = []

    init() {}

    init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        pending = try container.decodeIfPresent([String: WeightWrite].self, forKey: .pending) ?? [:]
        written = try container.decodeIfPresent([String: WrittenSample].self, forKey: .written) ?? [:]
        pendingDeletes = try container.decodeIfPresent(Set<String>.self, forKey: .pendingDeletes) ?? []
    }
}

struct WrittenSample: Codable, Hashable {
    let sessionID: UUID
    let observationID: UUID
    let sampleID: UUID
}
