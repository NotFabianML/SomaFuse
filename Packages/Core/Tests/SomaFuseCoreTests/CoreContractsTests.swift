import Foundation
import Testing
import SomaFuseCore

private let sessionID = UUID(uuidString: "00000000-0000-0000-0000-000000000001")!
private let instant = Date(timeIntervalSince1970: 1_700_000_000)

private func identifier(_ text: String) throws -> Identifier { try Identifier(text) }

private func source(_ provider: String = "synthetic", sample: String? = "s1") throws -> Source {
    try Source(
        provider: identifier(provider),
        key: identifier("local-1"),
        acquiredAt: instant,
        sampleID: sample.map { try Identifier($0) }
    )
}

private func roundTrip<T: Codable & Equatable>(_ value: T) throws -> T {
    try JSONDecoder().decode(T.self, from: JSONEncoder().encode(value))
}

private func observation(
    _ metric: Metric,
    _ value: ObservationValue,
    unit: SomaFuseCore.MeasurementUnit,
    origin: Origin = .measured
) throws -> Observation {
    try Observation(
        id: UUID(),
        sessionID: sessionID,
        metric: metric,
        origin: origin,
        input: value,
        inputUnit: unit,
        source: source()
    )
}

private func profile() throws -> Profile {
    try Profile(revision: ProfileRevisionID(), createdAt: instant, inputs: ProfileInputs(heightCentimeters: 170))
}

@Suite struct ObservationTests {
    @Test func preservesInputAndConvertsToCanonicalUnit() throws {
        let original = try observation(.weight, .scalar(Scalar(150)), unit: .pound, origin: .imported(.estimated))
        #expect(original.inputUnit == .pound)
        #expect(original.input == .scalar(try Scalar(150)))
        #expect(original.value == .scalar(try Scalar(150 * 0.45359237)))
        #expect(try roundTrip(original) == original)
    }

    @Test func missingIsExplicitAndRoundTrips() throws {
        let missing = try observation(.resistance, .missing(.notReported), unit: .ohm)
        #expect(missing.value == .missing(.notReported))
        #expect(try roundTrip(missing) == missing)
    }

    @Test func rejectsIncompatibleUnitsAndInvalidValues() throws {
        #expect(throws: CoreError.incompatibleUnit(metric: .weight, unit: .ohm)) {
            try observation(.weight, .scalar(Scalar(70)), unit: .ohm)
        }
        #expect(throws: CoreError.unorderedInterval) { try Interval(lower: Scalar(2), upper: Scalar(1)) }
        #expect(throws: CoreError.nonFiniteValue) { try Scalar(.infinity) }
    }

    @Test func decodeEnforcesInvariants() throws {
        let valid = try observation(.weight, .scalar(Scalar(70)), unit: .kilogram)
        let encoded = try #require(String(data: JSONEncoder().encode(valid), encoding: .utf8))
        let tampered = encoded.replacingOccurrences(of: "\"inputUnit\":\"kilogram\"", with: "\"inputUnit\":\"ohm\"")
        #expect(tampered != encoded)
        #expect(throws: CoreError.self) { try JSONDecoder().decode(Observation.self, from: Data(tampered.utf8)) }

        let badProfile = #"{"revision":{"rawValue":"00000000-0000-0000-0000-000000000002"},"createdAt":0,"inputs":{"heightCentimeters":-1}}"#
        #expect(throws: CoreError.self) { try JSONDecoder().decode(Profile.self, from: Data(badProfile.utf8)) }
    }
}

@Suite struct RecordTests {
    @Test func sessionAndProfileRoundTrip() throws {
        let time = try CaptureTime(
            instant: instant,
            utcOffsetSeconds: -18_000,
            deviceClock: DeviceClock(instant: instant.addingTimeInterval(9), status: .suspect)
        )
        let session = Session(id: sessionID, time: time, state: .candidate)
        #expect(try roundTrip(session) == session)
        #expect(throws: CoreError.invalidUtcOffset) { try CaptureTime(instant: instant, utcOffsetSeconds: 999_999) }

        let record = try profile()
        #expect(try roundTrip(record) == record)
        #expect(throws: CoreError.nonPositiveHeight) { try ProfileInputs(heightCentimeters: 0) }
    }

    @Test func birthDateAndSexAreValidatedAndBackwardCompatible() throws {
        let now = Date(timeIntervalSince1970: 1_800_000_000)
        let birth = now.addingTimeInterval(-40 * 365.25 * 86_400)
        #expect(throws: CoreError.invalidBirthDate) { try ProfileInputs(birthDate: now.addingTimeInterval(86_400), now: now) }
        #expect(throws: CoreError.invalidBirthDate) { try ProfileInputs(birthDate: now.addingTimeInterval(-121 * 365.25 * 86_400), now: now) }

        let inputs = try ProfileInputs(birthDate: birth, sex: .female, now: now)
        #expect(inputs.ageYears(at: now) == 40)
        #expect(inputs.ageYears(at: birth.addingTimeInterval(-86_400)) == nil)
        let json = try String(decoding: JSONEncoder().encode(inputs), as: UTF8.self)
        #expect(json.contains(#""sex":"female""#) && json.contains(#""birthDate":""#))
        #expect(try JSONDecoder().decode(ProfileInputs.self, from: Data(json.utf8)).sex == .female)

        let old = try JSONDecoder().decode(ProfileInputs.self, from: Data(#"{"heightCentimeters":170}"#.utf8))
        #expect(old.birthDate == nil && old.sex == nil && old.heightCentimeters == 170)
    }

    @Test func estimateLineageIsVerifiedAgainstSnapshot() throws {
        let weight = try observation(.weight, .scalar(Scalar(70)), unit: .kilogram)
        let snapshot = InputSnapshot(profile: try profile(), observations: [weight], capabilities: nil)
        let inputs = try EstimateInputs(snapshot: snapshot)
        let model = try ModelIdentity(identifier: identifier("bmi"), version: identifier("1"))

        let estimate = try Estimate(
            sessionID: sessionID,
            model: model,
            metric: .bodyMassIndex,
            inputs: inputs,
            outcome: .available(Quantity(value: Scalar(24.2), unit: .kilogramPerSquareMeter))
        )
        #expect(try roundTrip(estimate) == estimate)
        try estimate.inputs.verify(against: snapshot)

        let other = InputSnapshot(profile: nil, observations: [weight], capabilities: nil)
        #expect(throws: CoreError.lineageMismatch) { try estimate.inputs.verify(against: other) }
        #expect(throws: CoreError.incompatibleUnit(metric: .bodyMassIndex, unit: .kilogram)) {
            try Estimate(
                sessionID: sessionID, model: model, metric: .bodyMassIndex, inputs: inputs,
                outcome: .available(Quantity(value: Scalar(1), unit: .kilogram))
            )
        }
        #expect(throws: CoreError.incompatibleUnit(metric: .fatFreeMass, unit: .pound)) {
            try Estimate(
                sessionID: sessionID, model: model, metric: .fatFreeMass, inputs: inputs,
                outcome: .available(Quantity(value: Scalar(70), unit: .pound))
            )
        }
        #expect(throws: CoreError.missingReason) { try UnavailableReason(restrictions: [], qualityFlags: []) }
        #expect(throws: CoreError.missingInputs) {
            try EstimateInputs(snapshot: InputSnapshot(profile: try profile(), observations: [], capabilities: nil))
        }
    }
}

struct SyntheticImpedanceAdapter: DeviceAdapter {
    let provider: Identifier
    let handle: SourceHandle

    init() throws {
        provider = try Identifier("synthetic-impedance")
        handle = SourceHandle(provider: provider, key: try Identifier("bench-1"))
    }

    func capabilities() throws -> CapabilityDescriptor {
        try CapabilityDescriptor(
            metrics: [MetricSupport(metric: .resistance, units: [.ohm]), MetricSupport(metric: .reactance, units: [.ohm])],
            acquisitionMode: .known(.liveStream),
            electrodePath: .unknown,
            frequencies: .known(Frequencies([5_000, 50_000])),
            impedanceComponents: .known([.resistance, .reactance])
        )
    }

    func discover() -> AsyncStream<DiscoveryEvent> {
        AsyncStream { continuation in
            if let capabilities = try? capabilities() {
                continuation.yield(.found(SourceDiscovery(handle: handle, capabilities: capabilities)))
            } else {
                continuation.yield(.failed(.malformedPayload))
            }
            continuation.finish()
        }
    }

    func start(_ source: SourceHandle, session: UUID) -> AsyncStream<AcquisitionEvent> {
        AsyncStream { continuation in
            do {
                continuation.yield(.progress(.receiving))
                continuation.yield(.observation(try Observation(
                    id: UUID(), sessionID: session, metric: .resistance, origin: .measured,
                    input: .scalar(Scalar(512.5)), inputUnit: .ohm,
                    source: Source(provider: provider, key: source.key, acquiredAt: instant, sampleID: nil)
                )))
            } catch {
                continuation.yield(.failed(.malformedPayload))
            }
            continuation.finish()
        }
    }

    func cancel() async {}
}

@Suite struct AdapterTests {
    @Test func secondAdapterUsesOnlyCorePorts() async throws {
        let adapter: any DeviceAdapter = try SyntheticImpedanceAdapter()
        var discovered: [SourceDiscovery] = []
        for await event in adapter.discover() {
            if case .found(let item) = event { discovered.append(item) }
        }
        let found = try #require(discovered.first)
        #expect(found.capabilities.electrodePath == .unknown)
        #expect(try roundTrip(found.capabilities) == found.capabilities)

        var observations: [Observation] = []
        for await event in adapter.start(found.handle, session: sessionID) {
            if case .observation(let item) = event { observations.append(item) }
        }
        #expect(observations.map(\.metric) == [.resistance])
        await adapter.cancel()
        await adapter.cancel()
    }

    @Test func capabilityEncodingIsCanonicalRegardlessOfInputOrder() throws {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let ordered = try CapabilityDescriptor(
            metrics: [MetricSupport(metric: .reactance, units: [.ohm]), MetricSupport(metric: .resistance, units: [.ohm])],
            acquisitionMode: .unknown, electrodePath: .unknown, frequencies: .unknown,
            impedanceComponents: .known([.reactance, .resistance])
        )
        let reversed = try CapabilityDescriptor(
            metrics: [MetricSupport(metric: .resistance, units: [.ohm]), MetricSupport(metric: .reactance, units: [.ohm])],
            acquisitionMode: .unknown, electrodePath: .unknown, frequencies: .unknown,
            impedanceComponents: .known([.resistance, .reactance])
        )
        let orderedData = try encoder.encode(ordered)
        let reversedData = try encoder.encode(reversed)
        #expect(orderedData == reversedData)
    }

    @Test func capabilitiesRejectInconsistentDeclarations() throws {
        #expect(throws: CoreError.incompatibleUnit(metric: .weight, unit: .ohm)) { try MetricSupport(metric: .weight, units: [.ohm]) }
        #expect(throws: CoreError.invalidFrequencies) { try Frequencies([]) }
        #expect(throws: CoreError.duplicateMetric(.weight)) {
            try CapabilityDescriptor(
                metrics: [MetricSupport(metric: .weight, units: [.kilogram]), MetricSupport(metric: .weight, units: [.pound])],
                acquisitionMode: .unknown, electrodePath: .unknown, frequencies: .unknown, impedanceComponents: .unknown
            )
        }
    }
}
