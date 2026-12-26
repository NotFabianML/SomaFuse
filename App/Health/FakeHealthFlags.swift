#if DEBUG
import Foundation

enum FakeHealthFlags {
    static var isRequested: Bool { ProcessInfo.processInfo.environment["SOMAFUSE_FAKE_HEALTH"] == "1" }

    static func flags(for readings: [(id: UUID, capturedAt: Date)]) -> (workout: Set<UUID>, shortSleep: Set<UUID>) {
        let newestFirst = readings.sorted { $0.capturedAt > $1.capturedAt }.map(\.id)
        return (Set(newestFirst.prefix(1)), Set(newestFirst.dropFirst().prefix(1)))
    }
}
#endif
