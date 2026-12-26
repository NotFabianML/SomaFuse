public enum StorageError: Error, Hashable, Sendable {
    case protectionFailed
    case backupExclusionFailed
    case openFailed
    case migrationFailed
    case newerSchema
    case sessionNotConfirmed
    case noObservations
    case observationSessionMismatch
    case duplicateObservation
    case duplicateSourceSample
    case conflict
    case missingReference
    case constraintViolation
    case corruptRecord
    case deletionFailed
    case exportFailed
    case unsupportedExportVersion
    case databaseFailure
}
