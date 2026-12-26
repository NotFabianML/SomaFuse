import Foundation
import SomaFuseCore
import SomaFuseXiaomi
import Testing

struct MiScaleFrameTests {
    @Test(arguments: Fixtures.decodable)
    func decodesFixture(_ fixture: Fixture) throws {
        let frame = try MiScaleFrame.decode(fixture.bytes).get()
        #expect(frame.weight == fixture.weight)
        #expect(frame.unit == fixture.unit)
        #expect(frame.isStabilized == fixture.isStabilized)
        #expect(frame.isLoadRemoved == fixture.isLoadRemoved)
        #expect(frame.impedanceOhms == fixture.impedanceOhms)
        if case .trusted = frame.deviceClock {
            #expect(fixture.clockIsTrusted)
        } else {
            #expect(!fixture.clockIsTrusted)
        }
    }

    @Test
    func decodesObservedWeighIn() throws {
        for (fixture, isImpedancePending) in Fixtures.observedWeighIn {
            let frame = try MiScaleFrame.decode(fixture.bytes).get()
            #expect(frame.weight == fixture.weight, "\(fixture.name)")
            #expect(frame.unit == fixture.unit, "\(fixture.name)")
            #expect(frame.isStabilized == fixture.isStabilized, "\(fixture.name)")
            #expect(frame.isImpedancePending == isImpedancePending, "\(fixture.name)")
            #expect(frame.impedanceOhms == fixture.impedanceOhms, "\(fixture.name)")
            #expect(frame.isLoadRemoved == fixture.isLoadRemoved, "\(fixture.name)")
        }
    }

    @Test
    func trustedClockCarriesTimestamp() throws {
        let frame = try MiScaleFrame.decode(Fixtures.stableKg.bytes).get()
        let expected = DateComponents(year: 2026, month: 1, day: 2, hour: 8, minute: 0, second: 0)
        #expect(frame.deviceClock == .trusted(expected))
    }

    @Test(arguments: Fixtures.rejected)
    func rejectsInvalidFrame(_ fixture: (name: String, hex: String, error: MiScaleFrameError)) {
        #expect(MiScaleFrame.decode(Hex.bytes(fixture.hex)) == .failure(fixture.error))
    }

    @Test
    func repeatedFrameDecodesIdentically() {
        #expect(MiScaleFrame.decode(Fixtures.stableKg.bytes) == MiScaleFrame.decode(Fixtures.stableKg.bytes))
    }

    @Test
    func pendingImpedanceHasNoReading() throws {
        let frame = try MiScaleFrame.decode(Hex.bytes("02 24 EA 07 01 02 08 00 00 FE FF D4 30")).get()
        #expect(frame.isImpedancePending)
        #expect(frame.impedanceOhms == nil)
    }

    @Test
    func lateImpedanceKeepsWeightAndAddsImpedance() throws {
        let early = try MiScaleFrame.decode(Hex.bytes(Fixtures.lateWeightOnly)).get()
        let late = try MiScaleFrame.decode(Hex.bytes(Fixtures.lateWithImpedance)).get()
        #expect(early.weight == late.weight)
        #expect(early.impedanceOhms == nil)
        #expect(late.impedanceOhms == 480)
    }
}

struct MiScaleObservationTests {
    private let session = UUID()
    private let source = Source(
        provider: try! Identifier("xiaomi"), key: try! Identifier("synthetic"), acquiredAt: Date(timeIntervalSince1970: 0), sampleID: nil)

    private func observations(_ fixture: Fixture) throws -> [Observation] {
        try MiScaleFrame.decode(fixture.bytes).get().observations(sessionID: session, source: source)
    }

    @Test
    func stableFrameYieldsWeightAndImpedance() throws {
        let result = try observations(Fixtures.stablePound)
        let weight = try #require(result.first { $0.metric == .weight })
        #expect(weight.origin == .measured)
        #expect(weight.inputUnit == .pound)
        #expect(weight.input == .scalar(try Scalar(138.5)))
        let impedance = try #require(result.first { $0.metric == .impedanceMagnitude })
        #expect(impedance.inputUnit == .ohm)
        #expect(impedance.value == .scalar(try Scalar(480)))
    }

    @Test
    func missingImpedanceIsReportedMissing() throws {
        let impedance = try #require(try observations(Fixtures.weightOnly).first { $0.metric == .impedanceMagnitude })
        #expect(impedance.input == .missing(.notReported))
    }

    @Test
    func candidateValuesMatchFrameObservations() throws {
        let frame = try MiScaleFrame.decode(Fixtures.stablePound.bytes).get()
        var counter = 0
        let makeID = { counter += 1; return UUID(uuidString: "00000000-0000-0000-0000-00000000000\(counter)")! }
        let fromFrame = try frame.observations(sessionID: session, source: source, makeID: makeID)
        counter = 0
        let fromValues = try MiScaleFrame.observations(
            weight: frame.weight, unit: frame.unit, impedanceOhms: frame.impedanceOhms,
            sessionID: session, source: source, makeID: makeID)
        #expect(fromFrame == fromValues)
    }

    @Test(arguments: [Fixtures.settling, Fixtures.removed])
    func unsettledFramesYieldNothing(_ fixture: Fixture) throws {
        #expect(try observations(fixture).isEmpty)
    }
}

struct MiScaleCapabilityTests {
    @Test
    func declaresUnconfirmedSingleMagnitude() {
        let descriptor = MiScaleCapabilities.descriptor
        #expect(descriptor.electrodePath == .known(.footToFoot))
        #expect(descriptor.impedanceComponents == .known([.magnitude]))
        #expect(descriptor.frequencies == .unknown)
        #expect(descriptor.acquisitionMode == .known(.advertisement))
        #expect(descriptor.metrics.map(\.metric) == [.impedanceMagnitude, .weight])
    }
}
