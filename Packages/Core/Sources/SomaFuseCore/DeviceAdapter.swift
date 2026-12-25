import Foundation

public struct SourceHandle: Hashable, Sendable, Codable {
    public let provider: Identifier
    public let key: Identifier

    public init(provider: Identifier, key: Identifier) {
        self.provider = provider
        self.key = key
    }
}

public struct SourceDiscovery: Hashable, Sendable {
    public let handle: SourceHandle
    public let capabilities: CapabilityDescriptor

    public init(handle: SourceHandle, capabilities: CapabilityDescriptor) {
        self.handle = handle
        self.capabilities = capabilities
    }
}

public enum AcquisitionProgress: String, Hashable, Sendable {
    case scanning
    case connecting
    case receiving
}

public enum DiscoveryEvent: Hashable, Sendable {
    case found(SourceDiscovery)
    case failed(AcquisitionFailure)
}

public enum AcquisitionEvent: Hashable, Sendable {
    case progress(AcquisitionProgress)
    case observation(Observation)
    case failed(AcquisitionFailure)
}

public enum AcquisitionFailure: Error, Hashable, Sendable {
    case permissionDenied
    case unavailable
    case timedOut
    case unsupportedCapability
    case malformedPayload
}

public protocol DeviceAdapter: Sendable {
    func discover() -> AsyncStream<DiscoveryEvent>
    func start(_ source: SourceHandle, session: UUID) -> AsyncStream<AcquisitionEvent>
    func cancel() async
}
