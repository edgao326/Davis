import Foundation

public struct Derivation: Codable, Equatable {
    public var id: UUID
    public var name: String
    public var spec: DerivationSpec
    public var live = true
    public var status: DerivationStatus = .ok
    public var output: OutputTarget
    public var result: AnalysisResult?
    public var inputRevisions: [UUID: UInt64] = [:]
    /// Names of input columns at the last run, so failures can name a deleted column.
    public var inputNames: [UUID: String] = [:]
    /// False until the engine has attempted the derivation once.
    public var hasRun = false
    public var frozen = false
    public var runRevision: UInt64 = 0
    /// Last successful run, including derivations that produce data but no result card.
    public var provenance: ResultProvenance?

    public init(id: UUID, name: String, spec: DerivationSpec, output: OutputTarget) {
        self.id = id
        self.name = name
        self.spec = spec
        self.output = output
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, spec, live, status, output, result, inputRevisions, inputNames, hasRun
        case frozen, runRevision, provenance
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        spec = try c.decode(DerivationSpec.self, forKey: .spec)
        live = try c.decode(Bool.self, forKey: .live)
        status = try c.decode(DerivationStatus.self, forKey: .status)
        output = try c.decode(OutputTarget.self, forKey: .output)
        result = try c.decodeIfPresent(AnalysisResult.self, forKey: .result)
        inputRevisions = try c.decode([UUID: UInt64].self, forKey: .inputRevisions)
        inputNames = try c.decode([UUID: String].self, forKey: .inputNames)
        hasRun = try c.decode(Bool.self, forKey: .hasRun)
        frozen = try c.decodeIfPresent(Bool.self, forKey: .frozen) ?? false
        runRevision = try c.decodeIfPresent(UInt64.self, forKey: .runRevision) ?? 0
        provenance = try c.decodeIfPresent(ResultProvenance.self, forKey: .provenance)
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(name, forKey: .name)
        try c.encode(spec, forKey: .spec)
        try c.encode(live, forKey: .live)
        try c.encode(status, forKey: .status)
        try c.encode(output, forKey: .output)
        try c.encodeIfPresent(result, forKey: .result)
        var rev = c.nestedUnkeyedContainer(forKey: .inputRevisions)
        for (k, v) in inputRevisions.sorted(by: { $0.key.uuidString < $1.key.uuidString }) {
            try rev.encode(k)
            try rev.encode(v)
        }
        var names = c.nestedUnkeyedContainer(forKey: .inputNames)
        for (k, v) in inputNames.sorted(by: { $0.key.uuidString < $1.key.uuidString }) {
            try names.encode(k)
            try names.encode(v)
        }
        try c.encode(hasRun, forKey: .hasRun)
        if frozen { try c.encode(frozen, forKey: .frozen) }
        if runRevision != 0 { try c.encode(runRevision, forKey: .runRevision) }
        try c.encodeIfPresent(provenance, forKey: .provenance)
    }
}

public enum DerivationStatus: Codable, Equatable {
    case ok
    case failed(String)
}

/// The table and column IDs a derivation owns. `matrix` is set for matrix formulas.
/// For a result-only study, `table` holds the derivation ID (not a table ID) and `columns` is empty.
public struct OutputTarget: Codable, Equatable {
    public var table: UUID
    public var columns: [UUID]
    public var matrix: UUID?

    public var tableID: UUID? { matrix == nil && !columns.isEmpty ? table : nil }

    public init(table: UUID, columns: [UUID], matrix: UUID? = nil) {
        self.table = table
        self.columns = columns
        self.matrix = matrix
    }
}
