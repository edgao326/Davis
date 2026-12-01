import Foundation

public struct ResultProvenance: Codable, Equatable {
    public struct Input: Codable, Equatable {
        public var name: String
        public var revision: UInt64

        public init(name: String, revision: UInt64) {
            self.name = name
            self.revision = revision
        }
    }

    public var derivation: UUID
    public var method: String
    public var inputs: [UUID: Input]
    public var settings: DerivationSpec
    public var rowScope: RowScope
    public var runRevision: UInt64

    public init(
        derivation: UUID, method: String, inputs: [UUID: Input], settings: DerivationSpec,
        rowScope: RowScope, runRevision: UInt64
    ) {
        self.derivation = derivation
        self.method = method
        self.inputs = inputs
        self.settings = settings
        self.rowScope = rowScope
        self.runRevision = runRevision
    }

    private enum CodingKeys: String, CodingKey {
        case derivation, method, inputs, settings, rowScope, runRevision
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(derivation, forKey: .derivation)
        try c.encode(method, forKey: .method)
        try c.encode(settings, forKey: .settings)
        try c.encode(rowScope, forKey: .rowScope)
        try c.encode(runRevision, forKey: .runRevision)
        try encodeStudyMap(inputs, to: c.nestedUnkeyedContainer(forKey: .inputs), sortedBy: \.uuidString)
    }
}

extension DerivationSpec {
    var provenanceScope: RowScope {
        switch self {
        case .study(let spec): return spec.input.scope
        case .statistics(let spec): return RowScope(rows: spec.rows)
        case .fit(let spec): return spec.input.provenanceScope
        case .fft(let spec): return spec.scope ?? .all
        case .fftFilter(let spec): return spec.input.provenanceScope
        case .smooth(let spec): return spec.input.provenanceScope
        case .interpolate(let spec): return spec.input.provenanceScope
        case .integrate(let spec): return spec.input.provenanceScope
        case .differentiate(let spec): return spec.input.provenanceScope
        default: return .all
        }
    }

    var provenanceMethod: String {
        switch self {
        case .study(let spec): return spec.method.rawValue
        case .fit(let spec): return spec.model.displayName
        default: return kindName
        }
    }
}

extension DataRange {
    fileprivate var provenanceScope: RowScope {
        RowScope(rows: rows, xMin: xMin, xMax: xMax)
    }
}
