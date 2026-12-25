import Foundation
import SomaFuseCore
import Testing
@testable import SomaFuseWeightExport

actor FakeWriter: WeightWriter {
    var saved: [String] = []
    var deleted: [String] = []
    var failuresRemaining = 0

    func failNext(_ count: Int) { failuresRemaining = count }

    func save(_ write: WeightWrite) async throws -> UUID {
        if failuresRemaining > 0 {
            failuresRemaining -= 1
            throw CoreError.missingInputs
        }
        saved.append(write.syncIdentifier)
        return UUID()
    }

    func delete(sampleIDs: [UUID]) async throws {}

    func delete(syncIdentifier: String) async throws {
        deleted.append(syncIdentifier)
    }
}

final class MemoryPersistence: WeightExportPersistence, @unchecked Sendable {
    private let lock = NSLock()
    private var data: Data?

    var isEmpty: Bool { lock.withLock { data == nil } }
    func load() throws -> Data? { lock.withLock { data } }
    func save(_ data: Data) throws { lock.withLock { self.data = data } }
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
        await queue.retryPending()
        await queue.retryPending()
        #expect(await writer.saved.count == 1)
        #expect(Set(await writer.saved) == pending)
        #expect(await queue.pendingIdentifiers.isEmpty)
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
        try await queue.sessionDeleted(sessionA.id)
        try await queue.sessionDeleted(sessionC.id)
        try await queue.sessionDeleted(UUID())
        #expect(await writer.deleted == [written[0]])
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
        await relaunched.retryPending()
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
}
