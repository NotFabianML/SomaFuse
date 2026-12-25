import Foundation
import SomaFuseStorage
import SomaFuseWeightExport

nonisolated struct WeightExportFileStore: WeightExportPersistence {
    let directory: URL
    private let security = SystemFileSecurity()

    @MainActor
    static var standard: WeightExportFileStore {
        WeightExportFileStore(directory: defaultDirectory)
    }

    @MainActor
    private static var defaultDirectory: URL {
        StoreLocation.directory
            .deletingLastPathComponent()
            .appending(path: "HealthExportQueue", directoryHint: .isDirectory)
    }

    private var file: URL { directory.appending(path: "queue.json", directoryHint: .notDirectory) }

    func load() throws -> Data? {
        guard FileManager.default.fileExists(atPath: file.path) else { return nil }
        return try Data(contentsOf: file)
    }

    func save(_ data: Data) throws {
        try security.prepareDirectory(directory)
        var options: Data.WritingOptions = [.atomic]
        #if os(iOS) && !targetEnvironment(simulator)
        options.insert(.completeFileProtectionUnlessOpen)
        #endif
        do {
            try data.write(to: file, options: options)
            try security.secure(file)
            try security.verify(file)
        } catch {
            try? FileManager.default.removeItem(at: file)
            throw error
        }
    }

    func clear() throws {
        guard FileManager.default.fileExists(atPath: directory.path) else { return }
        try FileManager.default.removeItem(at: directory)
    }
}
