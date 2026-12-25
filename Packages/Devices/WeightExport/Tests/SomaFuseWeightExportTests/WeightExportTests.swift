import Foundation
import SomaFuseCore
import Testing
@testable import SomaFuseWeightExport

actor FakeWriter: WeightWriter {
    var saved: [String] = []
    var deleted: [String] = []
    var failuresRemaining = 0
    var deleteFailures = 0
    var existing: [String: UUID] = [:]
    var lookupFails = false
    private var afterSave: (@Sendable () async throws -> Void)?

    func failDeletes(_ count: Int) { deleteFailures = count }
    func setExisting(_ identifier: String, _ id: UUID) { existing[identifier] = id }

    func failLookups() { lookupFails = true }

    func existingSampleID(syncIdentifier: String) async throws -> UUID? {
        if lookupFails { throw CoreError.missingInputs }
        return existing[syncIdentifier]
    }

    func failNext(_ count: Int) { failuresRemaining = count }

    func afterNextSave(_ action: @escaping @Sendable () async throws -> Void) {
        afterSave = action
    }

    func save(_ write: WeightWrite) async throws -> UUID {
        if failuresRemaining > 0 {
            failuresRemaining -= 1
            throw CoreError.missingInputs
        }
        saved.append(write.syncIdentifier)
        let action = afterSave
        afterSave = nil
        try await action?()
        return UUID()
    }

    func delete(sampleIDs: [UUID]) async throws {}

    func delete(syncIdentifier: String) async throws {
        if deleteFailures > 0 {
            deleteFailures -= 1
            throw CoreError.missingInputs
        }
        deleted.append(syncIdentifier)
    }
}

final class MemoryPersistence: WeightExportPersistence, @unchecked Sendable {
    private let lock = NSLock()
    private var data: Data?
    private var loadFailures = 0
    private var saveFailures = 0

    private(set) var saveCount = 0
    func failLoads(_ count: Int) { lock.withLock { loadFailures = count } }
    func failSaves(_ count: Int) { lock.withLock { saveFailures = count } }
    var stored: Data? { lock.withLock { data } }

    var isEmpty: Bool { lock.withLock { data == nil } }
    func load() throws -> Data? {
        try lock.withLock {
            if loadFailures > 0 {
                loadFailures -= 1
                throw CoreError.missingInputs
            }
            return data
        }
    }

    func save(_ data: Data) throws {
        try lock.withLock {
            if saveFailures > 0 {
                saveFailures -= 1
                throw CoreError.missingInputs
            }
            saveCount += 1
            self.data = data
        }
    }
    func clear() throws { lock.withLock { data = nil } }
}

private func fixture(
    origin: Origin = .measured,
    state: SessionState = .confirmed,
    kilograms: Double = 70.5
) throws -> (Session, [Observation]) {
    let sessionID = UUID()
    let time = try CaptureTime(instant: Date(timeIntervalSince1970: 1_700_000_000), utcOffsetSeconds: 0)
    let session = Session(id: sessionID, time: time, state: state)
    let source = Source(provider: try Identifier("synthetic"), key: try Identifier("fixture"), acquiredAt: time.instant, sampleID: nil)
    let observation = try Observation(
        id: UUID(),
        sessionID: sessionID,
        metric: .weight,
        origin: origin,
        input: .scalar(try Scalar(kilograms)),
        inputUnit: .kilogram,
        source: source
    )
    return (session, [observation])
}

@Suite struct WeightExportTests {
    @Test func defaultOffWritesNothing() async throws {
        let (session, observations) = try fixture()
        let writer = FakeWriter()
        let queue = WeightExportQueue(writer: writer)
        let outcome = await queue.submit(setting: .default, session: session, observations: observations)
        #expect(WeightExportSetting.default == .off)
        #expect(outcome == .rejected(.exportDisabled))
        #expect(await writer.saved.isEmpty)
        #expect(await queue.pendingIdentifiers.isEmpty)
    }

    @Test func manualAndImportedAreRejected() throws {
        for origin in [Origin.manual, .imported(.measured), .imported(.estimated), .imported(.unknown)] {
            let (session, observations) = try fixture(origin: origin)
            #expect(WeightExportPolicy.plan(setting: .on, session: session, observations: observations) == .failure(.notMeasured))
        }
    }

    @Test func unconfirmedIsRejected() throws {
        for state in [SessionState.stable, .candidate, .timedOut, .cancelled, .failed] {
            let (session, observations) = try fixture(state: state)
            #expect(WeightExportPolicy.plan(setting: .on, session: session, observations: observations) == .failure(.notConfirmed))
        }
    }

    @Test func retryAfterFailureWritesOnceWithSameIdentifier() async throws {
        let (session, observations) = try fixture()
        let writer = FakeWriter()
        await writer.failNext(1)
        let queue = WeightExportQueue(writer: writer)
        #expect(await queue.submit(setting: .on, session: session, observations: observations) == .pending)
        #expect(await writer.saved.isEmpty)
        let pending = await queue.pendingIdentifiers
        await queue.retryPending(setting: .on)
        await queue.retryPending(setting: .on)
        #expect(await writer.saved.count == 1)
        #expect(Set(await writer.saved) == pending)
        #expect(await queue.pendingIdentifiers.isEmpty)
    }

    @Test func failedDuplicateLookupStillWrites() async throws {
        let (session, observations) = try fixture()
        let writer = FakeWriter()
        await writer.failLookups()
        let queue = WeightExportQueue(writer: writer)
        #expect(await queue.submit(setting: .on, session: session, observations: observations) == .written)
        #expect(await writer.saved.count == 1)
    }

    @Test func repeatSubmitOfCompletedWriteDoesNothing() async throws {
        let (session, observations) = try fixture()
        let writer = FakeWriter()
        let queue = WeightExportQueue(writer: writer)
        #expect(await queue.submit(setting: .on, session: session, observations: observations) == .written)
        #expect(await queue.submit(setting: .on, session: session, observations: observations) == .alreadyWritten)
        #expect(await writer.saved.count == 1)
    }

    @Test func localDeletionDeletesOnlyOwnWrite() async throws {
        let (sessionA, observationsA) = try fixture()
        let (sessionB, observationsB) = try fixture(kilograms: 82)
        let (sessionC, observationsC) = try fixture(kilograms: 60)
        let writer = FakeWriter()
        let queue = WeightExportQueue(writer: writer)
        _ = await queue.submit(setting: .on, session: sessionA, observations: observationsA)
        _ = await queue.submit(setting: .on, session: sessionB, observations: observationsB)
        await writer.failNext(1)
        _ = await queue.submit(setting: .on, session: sessionC, observations: observationsC)
        let written = await writer.saved
        await queue.sessionDeleted(sessionA.id)
        await queue.sessionDeleted(sessionC.id)
        await queue.sessionDeleted(UUID())
        let deleted = await writer.deleted
        #expect(deleted.count == 2)
        #expect(deleted.contains(written[0]))
        #expect(!deleted.contains(written[1]))
        #expect(await queue.pendingIdentifiers.isEmpty)
        #expect(await queue.completedIdentifiers == [written[1]])
    }

    @Test func pendingSurvivesNewQueueInstance() async throws {
        let (session, observations) = try fixture()
        let persistence = MemoryPersistence()
        let writer = FakeWriter()
        await writer.failNext(1)
        let first = WeightExportQueue(writer: writer, persistence: persistence)
        #expect(await first.submit(setting: .on, session: session, observations: observations) == .pending)
        let relaunched = WeightExportQueue(writer: writer, persistence: persistence)
        #expect(await relaunched.pendingIdentifiers == (await first.pendingIdentifiers))
        await relaunched.retryPending(setting: .on)
        #expect(await writer.saved.count == 1)
        #expect(await relaunched.pendingIdentifiers.isEmpty)
    }

    @Test func successfulWriteRecordsSampleID() async throws {
        let (session, observations) = try fixture()
        let persistence = MemoryPersistence()
        let queue = WeightExportQueue(writer: FakeWriter(), persistence: persistence)
        #expect(await queue.submit(setting: .on, session: session, observations: observations) == .written)
        #expect(await queue.pendingIdentifiers.isEmpty)
        let observationID = observations[0].id
        let relaunched = WeightExportQueue(writer: FakeWriter(), persistence: persistence)
        #expect(await relaunched.samplesToDelete(for: [observationID]).count == 1)
        #expect(await relaunched.samplesToDelete(for: [UUID()]).isEmpty)
    }

    @Test func clearEmptiesStateAndStorage() async throws {
        let (session, observations) = try fixture()
        let persistence = MemoryPersistence()
        let writer = FakeWriter()
        await writer.failNext(1)
        let queue = WeightExportQueue(writer: writer, persistence: persistence)
        _ = await queue.submit(setting: .on, session: session, observations: observations)
        try await queue.clear()
        #expect(await queue.pendingIdentifiers.isEmpty)
        #expect(persistence.isEmpty)
        #expect(await WeightExportQueue(writer: writer, persistence: persistence).pendingIdentifiers.isEmpty)
    }

    @Test func loadFailureNeverOverwritesStoredData() async throws {
        let (session, observations) = try fixture()
        let persistence = MemoryPersistence()
        let writer = FakeWriter()
        await writer.failNext(1)
        let first = WeightExportQueue(writer: writer, persistence: persistence)
        _ = await first.submit(setting: .on, session: session, observations: observations)
        let before = persistence.stored
        let saves = persistence.saveCount
        persistence.failLoads(2)
        let relaunched = WeightExportQueue(writer: writer, persistence: persistence)
        await relaunched.retryPending(setting: .on)
        #expect(persistence.saveCount == saves)
        #expect(await writer.saved.isEmpty)
        await relaunched.retryPending(setting: .on)
        #expect(await writer.saved.count == 1)
        #expect(await relaunched.pendingIdentifiers.isEmpty)
        #expect(before != nil)
    }

    @Test func persistFailureAfterSaveDoesNotDuplicateAndIsRetried() async throws {
        let (session, observations) = try fixture()
        let persistence = MemoryPersistence()
        let writer = FakeWriter()
        let queue = WeightExportQueue(writer: writer, persistence: persistence)
        persistence.failSaves(1)
        _ = await queue.submit(setting: .on, session: session, observations: observations)
        #expect(await writer.saved.count == 1)
        await queue.retryPending(setting: .on)
        #expect(await writer.saved.count == 1)
        let relaunched = WeightExportQueue(writer: writer, persistence: persistence)
        #expect(await relaunched.pendingIdentifiers.isEmpty)
        #expect(await relaunched.completedIdentifiers.count == 1)
    }

    @Test func crashBeforePersistAdoptsExistingSample() async throws {
        let (session, observations) = try fixture()
        let writer = FakeWriter()
        await writer.failNext(1)
        let persistence = MemoryPersistence()
        let queue = WeightExportQueue(writer: writer, persistence: persistence)
        _ = await queue.submit(setting: .on, session: session, observations: observations)
        let identifier = try #require(await queue.pendingIdentifiers.first)
        let sampleID = UUID()
        await writer.setExisting(identifier, sampleID)
        await queue.retryPending(setting: .on)
        #expect(await writer.saved.isEmpty)
        #expect(await queue.samplesToDelete(for: [observations[0].id]) == [sampleID])
    }

    @Test func failedHealthDeleteStaysPendingAndRetries() async throws {
        let (session, observations) = try fixture()
        let persistence = MemoryPersistence()
        let writer = FakeWriter()
        let queue = WeightExportQueue(writer: writer, persistence: persistence)
        _ = await queue.submit(setting: .on, session: session, observations: observations)
        await writer.failDeletes(1)
        await queue.sessionDeleted(session.id)
        #expect(await queue.pendingDeleteIdentifiers.count == 1)
        let relaunched = WeightExportQueue(writer: writer, persistence: persistence)
        #expect(await relaunched.pendingDeleteIdentifiers.count == 1)
        await relaunched.retryPending(setting: .off)
        #expect(await relaunched.pendingDeleteIdentifiers.isEmpty)
        #expect(await writer.deleted.count == 1)
    }

    @Test func retryWithExportOffDoesNotWrite() async throws {
        let (session, observations) = try fixture()
        let writer = FakeWriter()
        await writer.failNext(1)
        let queue = WeightExportQueue(writer: writer)
        _ = await queue.submit(setting: .on, session: session, observations: observations)
        await queue.retryPending(setting: .off)
        #expect(await writer.saved.isEmpty)
    }

    @Test func retryRechecksConsentBetweenWrites() async throws {
        let writer = FakeWriter()
        let queue = WeightExportQueue(writer: writer)
        await writer.failNext(2)
        for _ in 0..<2 {
            let (session, observations) = try fixture()
            #expect(await queue.submit(setting: .on, session: session, observations: observations) == .pending)
        }

        await queue.retryPending(setting: .on) { await writer.saved.isEmpty }

        #expect(await writer.saved.count == 1)
        #expect(await queue.pendingIdentifiers.count == 1)
    }

    @Test func saveFinishingAfterClearCannotRestorePendingDeletes() async throws {
        let (session, observations) = try fixture()
        let persistence = MemoryPersistence()
        let writer = FakeWriter()
        let queue = WeightExportQueue(writer: writer, persistence: persistence)
        await writer.failDeletes(1)
        await writer.afterNextSave { try await queue.clear() }

        _ = await queue.submit(setting: .on, session: session, observations: observations)

        #expect(await writer.saved.count == 1)
        #expect(persistence.isEmpty)
        let relaunched = WeightExportQueue(writer: writer, persistence: persistence)
        #expect(await relaunched.pendingIdentifiers.isEmpty)
        #expect(await relaunched.completedIdentifiers.isEmpty)
        #expect(await relaunched.pendingDeleteIdentifiers.isEmpty)
    }

    @Test func clearFailureKeepsState() async throws {
        let (session, observations) = try fixture()
        let writer = FakeWriter()
        await writer.failNext(1)
        let queue = WeightExportQueue(writer: writer, persistence: FailingClear())
        _ = await queue.submit(setting: .on, session: session, observations: observations)
        await #expect(throws: CoreError.self) { try await queue.clear() }
        #expect(await queue.pendingIdentifiers.count == 1)
    }
}

struct FailingClear: WeightExportPersistence {
    func load() throws -> Data? { nil }
    func save(_ data: Data) throws {}
    func clear() throws { throw CoreError.missingInputs }
}
