import Foundation
import SomaFuseWeightExport

nonisolated struct WeightExportFileStore: WeightExportPersistence {
    let directory: URL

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
        try prepareDirectory()
        #if os(iOS) && !targetEnvironment(simulator)
        try data.write(to: file, options: [.atomic, .completeFileProtectionUnlessOpen])
        #else
        try data.write(to: file, options: .atomic)
        #endif
        try excludeFromBackup(file)
    }

    func clear() throws {
        guard FileManager.default.fileExists(atPath: directory.path) else { return }
        try FileManager.default.removeItem(at: directory)
    }

    private func prepareDirectory() throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try excludeFromBackup(directory)
        #if os(iOS) && !targetEnvironment(simulator)
        try FileManager.default.setAttributes([.protectionKey: FileProtectionType.completeUnlessOpen], ofItemAtPath: directory.path)
        #endif
    }

    private func excludeFromBackup(_ url: URL) throws {
        var target = url
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        try target.setResourceValues(values)
    }
}
