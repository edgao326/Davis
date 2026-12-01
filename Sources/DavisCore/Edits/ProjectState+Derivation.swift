import Foundation

extension ProjectState {
    /// The output column signature (name, kind) each spec writes, in order.
    public static func outputSignature(of spec: DerivationSpec) -> [(String, ColumnKind)] {
        switch spec {
        case .columnFormula, .matrixFormula, .study:
            return []
        case .fit(let s):
            var columns: [(String, ColumnKind)] = [("x", .number), ("fit", .number)]
            if s.residuals {
                columns += [("x data", .number), ("residual", .number)]
            }
            return columns
        case .statistics(let s):
            switch s.kind {
            case .columns:
                return [
                    ("Column", .text), ("n", .number), ("Mean", .number), ("SD", .number),
                    ("Variance", .number), ("SE", .number), ("Sum", .number), ("Min", .number),
                    ("iMin", .number), ("Max", .number), ("iMax", .number), ("Median", .number),
                ]
            case .rows:
                return [
                    ("Row", .number), ("n", .number), ("Mean", .number), ("SD", .number),
                    ("Variance", .number), ("Sum", .number), ("Min", .number), ("Max", .number),
                ]
            case .quartiles:
                return [
                    ("Column", .text), ("n", .number), ("Min", .number), ("Q1", .number),
                    ("Median", .number), ("Q3", .number), ("Max", .number), ("IQR", .number),
                ]
            case .pearson, .spearman:
                let coefficient = s.kind == .pearson ? "Pearson r" : "Spearman ρ"
                return [("Column 1", .text), ("Column 2", .text), ("n", .number), (coefficient, .number)]
            }
        case .fft(let s):
            let xName = s.inverse ? "Time" : "Frequency"
            return [
                (xName, .number), ("Real", .number), ("Imaginary", .number),
                ("Amplitude", .number), ("Phase", .number),
            ]
        case .fftFilter:
            return [("x", .number), ("filtered", .number)]
        case .smooth:
            return [("x", .number), ("smoothed", .number)]
        case .interpolate:
            return [("x", .number), ("interpolated", .number)]
        case .integrate:
            return [("x", .number), ("integral", .number)]
        case .differentiate:
            return [("x", .number), ("derivative", .number)]
        case .correlate:
            return [("Lag", .number), ("Correlation", .number)]
        case .convolve:
            return [("Index", .number), ("Result", .number)]
        case .frequencyCount:
            return [("Bins", .number), ("Quantity", .number), ("Sum", .number), ("Percent", .number)]
        }
    }

    /// Creates the output table and columns of a derivation (marked `.derived`)
    /// and registers it. The engine fills values on the next update.
    @discardableResult
    public mutating func addDerivation(name: String, spec: DerivationSpec) throws -> UUID {
        let id = UUID()
        let output = try makeOutputTarget(for: spec, owner: id, name: name)
        derivations[id] = Derivation(id: id, name: uniqueName(name), spec: spec, output: output)
        return id
    }

    public mutating func updateDerivation(_ id: UUID, spec: DerivationSpec) throws {
        guard var derivation = derivations[id] else {
            throw EditError("That analysis does not exist.")
        }
        guard spec.kindName == derivation.spec.kindName else {
            throw EditError("The analysis kind cannot be changed.")
        }
        guard !derivation.frozen else {
            throw EditError("A frozen analysis cannot be changed.")
        }
        derivation.spec = spec
        derivation.inputRevisions = [:]
        derivation.hasRun = false
        derivations[id] = derivation
        try syncOutputColumns(of: id)
    }

    /// Removes the derivation and its result card. `keepOutputs` leaves the
    /// output columns as plain data; otherwise the owned output table goes too.
    public mutating func removeDerivation(_ id: UUID, keepOutputs: Bool) throws {
        guard let derivation = derivations[id] else {
            throw EditError("That analysis does not exist.")
        }
        derivations.removeValue(forKey: id)
        results.removeAll { $0.derivation == id }
        switch derivation.spec {
        case .columnFormula(let s):
            if let table = tables[s.table],
                let index = table.columns.firstIndex(where: { $0.id == s.column })
            {
                var copy = table
                copy.columns[index].source = .user
                tables[s.table] = copy
            }
        case .matrixFormula(let s):
            matrices[s.matrix]?.formula = nil
        default:
            if keepOutputs {
                markOutputColumnsUser(derivation.output)
            } else if let table = derivation.output.tableID {
                try? delete(.table(table))
            }
        }
    }

    /// Stops a derivation updating and turns its outputs into plain data.
    public mutating func freeze(_ id: UUID) throws {
        guard let derivation = derivations[id] else {
            throw EditError("That analysis does not exist.")
        }
        derivations[id]?.live = false
        derivations[id]?.frozen = true
        markOutputColumnsUser(derivation.output)
    }

    private mutating func markOutputColumnsUser(_ output: OutputTarget) {
        guard let id = output.tableID, var table = tables[id] else { return }
        for index in table.columns.indices where output.columns.contains(table.columns[index].id) {
            table.columns[index].source = .user
        }
        tables[id] = table
    }

    private mutating func makeOutputTarget(
        for spec: DerivationSpec, owner: UUID,
        name: String
    ) throws -> OutputTarget {
        switch spec {
        case .columnFormula(let s):
            guard var table = tables[s.table] else {
                throw EditError("That table does not exist.")
            }
            guard let index = table.columns.firstIndex(where: { $0.id == s.column }) else {
                throw EditError("That column does not exist.")
            }
            table.columns[index].source = .derived(owner)
            tables[s.table] = table
            return OutputTarget(table: s.table, columns: [s.column])
        case .matrixFormula(let s):
            guard matrices[s.matrix] != nil else {
                throw EditError("That matrix does not exist.")
            }
            return OutputTarget(table: s.matrix, columns: [], matrix: s.matrix)
        case .study:
            return OutputTarget(table: owner, columns: [])
        default:
            let signature = Self.outputSignature(of: spec)
            let rows = inputRowCount(of: spec)
            let tableID = try addTable(name: uniqueName(name), rows: rows, columns: 0)
            var columnIDs: [UUID] = []
            for (columnName, kind) in signature {
                var column = Column(
                    id: UUID(), name: columnName,
                    values: .empty(kind: kind, count: rows))
                column.source = .derived(owner)
                tables[tableID]?.columns.append(column)
                columnIDs.append(column.id)
            }
            return OutputTarget(table: tableID, columns: columnIDs)
        }
    }

    private func inputRowCount(of spec: DerivationSpec) -> Int {
        let tableID: UUID?
        switch spec {
        case .fit(let s): tableID = s.input.table
        case .statistics: return 0
        case .fft(let s): tableID = s.table
        case .fftFilter(let s): tableID = s.input.table
        case .smooth(let s): tableID = s.input.table
        case .interpolate: return spec.interpolatePoints
        case .integrate(let s): tableID = s.input.table
        case .differentiate(let s): tableID = s.input.table
        case .correlate(let s): tableID = s.table
        case .convolve(let s): tableID = s.table
        case .frequencyCount(let s): tableID = s.table
        case .columnFormula, .matrixFormula, .study: tableID = nil
        }
        return tableID.flatMap { tables[$0]?.rowCount } ?? 0
    }

    /// Adds or drops output columns so they match the (possibly changed) spec.
    private mutating func syncOutputColumns(of id: UUID) throws {
        guard let derivation = derivations[id] else { return }
        let signature = Self.outputSignature(of: derivation.spec)
        guard !signature.isEmpty, var table = tables[derivation.output.table] else { return }
        var columns = derivation.output.columns
        while columns.count < signature.count {
            var column = Column(
                id: UUID(), name: "",
                values: .number([Double](repeating: .nan, count: table.rowCount)))
            column.source = .derived(id)
            table.columns.append(column)
            columns.append(column.id)
        }
        while columns.count > signature.count {
            let last = columns.removeLast()
            table.columns.removeAll { $0.id == last }
        }
        for (index, target) in columns.enumerated() {
            let (name, _) = signature[index]
            if let ci = table.columns.firstIndex(where: { $0.id == target }) {
                table.columns[ci].name = name
            }
        }
        tables[derivation.output.table] = table
        derivations[id]?.output.columns = columns
    }
}

extension DerivationSpec {
    fileprivate var interpolatePoints: Int {
        if case .interpolate(let s) = self { return s.points }
        return 0
    }

    var kindName: String {
        switch self {
        case .columnFormula: return "columnFormula"
        case .matrixFormula: return "matrixFormula"
        case .fit: return "fit"
        case .statistics: return "statistics"
        case .fft: return "fft"
        case .fftFilter: return "fftFilter"
        case .smooth: return "smooth"
        case .interpolate: return "interpolate"
        case .integrate: return "integrate"
        case .differentiate: return "differentiate"
        case .correlate: return "correlate"
        case .convolve: return "convolve"
        case .frequencyCount: return "frequencyCount"
        case .study: return "study"
        }
    }
}
