import Foundation

enum StoreLocation {
    static var directory: URL {
        URL.applicationSupportDirectory.appending(path: name, directoryHint: .isDirectory)
    }

    private static var name: String {
        #if DEBUG
        ProcessInfo.processInfo.environment["SOMAFUSE_STORE_NAME"] ?? "Health"
        #else
        "Health"
        #endif
    }
}
