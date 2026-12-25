import Foundation

public protocol WeightExportPersistence: Sendable {
    func load() throws -> Data?
    func save(_ data: Data) throws
    func clear() throws
}

struct WeightExportState: Codable, Equatable {
    var pending: [String: WeightWrite] = [:]
    var written: [String: WrittenSample] = [:]
}

struct WrittenSample: Codable, Hashable {
    let sessionID: UUID
    let observationID: UUID
    let sampleID: UUID
}
