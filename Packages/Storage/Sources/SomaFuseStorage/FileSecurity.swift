import Foundation

public enum FileProtectionEnforcement: Hashable, Sendable {
    case enforced
    case unavailableOnPlatform
}

protocol FileSecurity: Sendable {
    var enforcement: FileProtectionEnforcement { get }
    func prepareDirectory(_ url: URL) throws
    func secure(_ url: URL) throws
    func verify(_ url: URL) throws
}

public struct SystemFileSecurity: FileSecurity {
    public init() {}

    #if os(iOS) && !targetEnvironment(simulator)
    static let protectionClass = FileProtectionType.completeUnlessOpen
    public var enforcement: FileProtectionEnforcement { .enforced }
    private static let writeOptions: Data.WritingOptions = [.atomic, .completeFileProtectionUnlessOpen]
    #else
    public var enforcement: FileProtectionEnforcement { .unavailableOnPlatform }
    private static let writeOptions: Data.WritingOptions = [.atomic]
    #endif

    public func prepareDirectory(_ url: URL) throws {
        do {
            try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        } catch {
            throw StorageError.openFailed
        }
        var isDirectory: ObjCBool = false
        guard FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory), isDirectory.boolValue else {
            throw StorageError.openFailed
        }
        try secure(url)
        try verify(url)
    }

    public func secure(_ url: URL) throws {
        var target = url
        var values = URLResourceValues()
        values.isExcludedFromBackup = true
        do {
            try target.setResourceValues(values)
        } catch {
            throw StorageError.backupExclusionFailed
        }
        #if os(iOS) && !targetEnvironment(simulator)
        do {
            try FileManager.default.setAttributes([.protectionKey: Self.protectionClass], ofItemAtPath: url.path)
        } catch {
            throw StorageError.protectionFailed
        }
        #endif
    }

    public func verify(_ url: URL) throws {
        let fresh = URL(fileURLWithPath: url.path)
        let excluded = try? fresh.resourceValues(forKeys: [.isExcludedFromBackupKey]).isExcludedFromBackup
        guard excluded == true else { throw StorageError.backupExclusionFailed }
        #if os(iOS) && !targetEnvironment(simulator)
        let attributes = try? FileManager.default.attributesOfItem(atPath: url.path)
        guard (attributes?[.protectionKey] as? FileProtectionType) == Self.protectionClass else {
            throw StorageError.protectionFailed
        }
        #endif
    }

    public func writeProtected(_ data: Data, to url: URL) throws {
        try writeProtected(data, to: url, using: self)
    }

    func writeProtected(_ data: Data, to url: URL, using security: some FileSecurity) throws {
        do {
            try data.write(to: url, options: Self.writeOptions)
            try security.secure(url)
            try security.verify(url)
        } catch {
            try? FileManager.default.removeItem(at: url)
            throw error
        }
    }
}
