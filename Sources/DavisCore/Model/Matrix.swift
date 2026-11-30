import Foundation

public struct Matrix: Equatable {
    public var id: UUID
    public var name: String
    public var label = ""
    public var rows: Int
    public var columns: Int
    public var values: [Double]
    public var xFrom = 1.0
    public var xTo: Double
    public var yFrom = 1.0
    public var yTo: Double
    public var format: ColumnFormat = .automatic(significant: 6)
    public var formula: String?
    public var revision: UInt64 = 0

    public init(id: UUID, name: String, rows: Int, columns: Int, values: [Double]? = nil) {
        self.id = id
        self.name = name
        self.rows = rows
        self.columns = columns
        self.values = values ?? [Double](repeating: .nan, count: Self.cellCount(rows: rows, columns: columns) ?? 0)
        xTo = Double(columns)
        yTo = Double(rows)
    }

    static func cellCount(rows: Int, columns: Int) -> Int? {
        guard rows > 0, columns > 0 else { return nil }
        let (count, overflow) = rows.multipliedReportingOverflow(by: columns)
        return !overflow && count <= 10_000_000 ? count : nil
    }

    public func value(row: Int, column: Int) -> Double? {
        guard row >= 0, row < rows, column >= 0, column < columns else { return nil }
        let (offset, overflow) = row.multipliedReportingOverflow(by: columns)
        guard !overflow else { return nil }
        let (index, indexOverflow) = offset.addingReportingOverflow(column)
        return !indexOverflow && values.indices.contains(index) ? values[index] : nil
    }
}

extension Matrix: Codable {
    public static func == (a: Matrix, b: Matrix) -> Bool {
        a.id == b.id && a.name == b.name && a.label == b.label && a.rows == b.rows
            && a.columns == b.columns
            && a.values.count == b.values.count
            && zip(a.values, b.values).allSatisfy { $0 == $1 || ($0.isNaN && $1.isNaN) }
            && a.xFrom == b.xFrom && a.xTo == b.xTo && a.yFrom == b.yFrom && a.yTo == b.yTo
            && a.format == b.format && a.formula == b.formula && a.revision == b.revision
    }

    private enum CodingKeys: String, CodingKey {
        case id, name, label, rows, columns, values, xFrom, xTo, yFrom, yTo, format, formula, revision
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        id = try c.decode(UUID.self, forKey: .id)
        name = try c.decode(String.self, forKey: .name)
        label = try c.decodeIfPresent(String.self, forKey: .label) ?? ""
        rows = try c.decode(Int.self, forKey: .rows)
        columns = try c.decode(Int.self, forKey: .columns)
        guard let count = Self.cellCount(rows: rows, columns: columns) else {
            throw DecodingError.dataCorruptedError(forKey: .rows, in: c, debugDescription: "Invalid matrix dimensions.")
        }
        if let ref = try? c.decode(MatrixValuesRef.self, forKey: .values),
            ref.file != nil
        {
            values = Matrix.decodeValuesFile(
                ref, count: count,
                decoder: decoder)
        } else {
            values =
                (try? c.decode([Double?].self, forKey: .values))?
                .map { $0 ?? .nan } ?? [Double](repeating: .nan, count: count)
        }
        guard values.count == count else {
            throw DecodingError.dataCorruptedError(forKey: .values, in: c, debugDescription: "Matrix data does not match its dimensions.")
        }
        xFrom = try c.decodeIfPresent(Double.self, forKey: .xFrom) ?? 1
        xTo = try c.decodeIfPresent(Double.self, forKey: .xTo) ?? Double(columns)
        yFrom = try c.decodeIfPresent(Double.self, forKey: .yFrom) ?? 1
        yTo = try c.decodeIfPresent(Double.self, forKey: .yTo) ?? Double(rows)
        format = try c.decodeIfPresent(ColumnFormat.self, forKey: .format) ?? .automatic(significant: 6)
        formula = try c.decodeIfPresent(String.self, forKey: .formula)
        revision = try c.decodeIfPresent(UInt64.self, forKey: .revision) ?? 0
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(name, forKey: .name)
        try c.encode(label, forKey: .label)
        try c.encode(rows, forKey: .rows)
        try c.encode(columns, forKey: .columns)
        if let key = DavisCodecContext.filesKey,
            let box = encoder.userInfo[key] as? CodecDataFiles
        {
            let file = "data/\(id.uuidString).f64"
            box.files[file] = CodecDataFiles.doublesData(values)
            try c.encode(
                MatrixValuesRef(
                    kind: "number", file: file,
                    count: values.count), forKey: .values)
        } else {
            try c.encode(values.map { $0.isNaN ? nil : $0 }, forKey: .values)
        }
        try c.encode(xFrom, forKey: .xFrom)
        try c.encode(xTo, forKey: .xTo)
        try c.encode(yFrom, forKey: .yFrom)
        try c.encode(yTo, forKey: .yTo)
        try c.encode(format, forKey: .format)
        try c.encodeIfPresent(formula, forKey: .formula)
        try c.encode(revision, forKey: .revision)
    }
}

private struct MatrixValuesRef: Codable {
    var kind: String
    var file: String?
    var count: Int
}

extension Matrix {
    fileprivate static func decodeValuesFile(
        _ ref: MatrixValuesRef, count: Int,
        decoder: Decoder
    ) -> [Double] {
        var data: Data?
        if let key = DavisCodecContext.filesKey,
            let box = decoder.userInfo[key] as? CodecDataFiles,
            let file = ref.file
        {
            if let found = box.files[file] {
                data = found
            } else {
                box.warnings.append(
                    "The data file \(file) is missing; the matrix was left empty.")
            }
        }
        return data.flatMap { CodecDataFiles.doubles($0, count: ref.count) }
            ?? [Double](repeating: .nan, count: count)
    }
}

public enum NoteKind: String, Codable, Equatable { case text, python }

public struct Note: Codable, Equatable {
    public var id: UUID
    public var name: String
    public var kind: NoteKind
    public var text: String

    public init(id: UUID, name: String, kind: NoteKind = .text, text: String = "") {
        self.id = id
        self.name = name
        self.kind = kind
        self.text = text
    }
}
