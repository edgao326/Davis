import DavisNumerics
import Foundation

public enum DiagnosticFigureRequest: Codable, Equatable {
    case groupedBox(table: UUID, response: UUID, group: UUID, scope: RowScope)
    case normalQQ(table: UUID, response: UUID, scope: RowScope)
    case residuals(fit: UUID)

    public var title: String {
        switch self {
        case .groupedBox: return "Grouped Box Plot"
        case .normalQQ: return "Normal Q–Q Plot"
        case .residuals: return "Residual Plot"
        }
    }

    public func sourceTable(in state: ProjectState) -> UUID? {
        switch self {
        case .groupedBox(let table, _, _, _), .normalQQ(let table, _, _): return table
        case .residuals(let id):
            guard let derivation = state.derivations[id], case .fit(let fit) = derivation.spec else { return nil }
            return fit.input.table
        }
    }

    public func resolve(in state: ProjectState) throws -> DiagnosticFigureData {
        switch self {
        case .groupedBox(let tid, let response, let group, let scope):
            let (table, values) = try self.response(response, in: tid, state: state)
            guard response != group, let groups = table.columns.first(where: { $0.id == group }) else {
                throw EditError("Choose a different column for the groups.")
            }
            let data = resolveStudyRows(table.rowCount, scope: scope, columns: [
                StudyColumn(requirement: StudyRoleRequirement(role: .response, label: "Values", kind: .numeric),
                    column: values),
                StudyColumn(requirement: StudyRoleRequirement(role: .group, label: "Groups", kind: .categorical),
                    column: groups),
            ])
            guard data.counts.used > 0 else { throw EditError("No usable values and group labels remain.") }
            let positions = Dictionary(uniqueKeysWithValues: data.groupOrder.enumerated().map { ($1, Double($0 + 1)) })
            return DiagnosticFigureData(
                xTitle: groups.axisTitle, yTitle: values.axisTitle,
                x: (data.categorical[.group] ?? []).map { positions[$0] ?? .nan },
                y: data.numeric[.response] ?? [], groupLabels: data.groupOrder, counts: data.counts)

        case .normalQQ(let tid, let response, let scope):
            let (table, values) = try self.response(response, in: tid, state: state)
            let data = resolveStudyRows(table.rowCount, scope: scope, columns: [
                StudyColumn(requirement: StudyRoleRequirement(role: .response, label: "Values", kind: .numeric),
                    column: values)
            ])
            let sorted = (data.numeric[.response] ?? []).sorted()
            guard sorted.count >= 2 else { throw EditError("Choose at least two usable values for a Q–Q plot.") }
            let n = Double(sorted.count)
            let quantiles = sorted.indices.map { NormalQuantile.standard((Double($0) + 0.5) / n) }
            return DiagnosticFigureData(
                xTitle: "Theoretical normal quantile", yTitle: values.axisTitle,
                x: quantiles, y: sorted, counts: data.counts)

        case .residuals(let id):
            return try Self.residualData(for: id, in: state)
        }
    }

    private func response(_ id: UUID, in tid: UUID, state: ProjectState) throws -> (Table, Column) {
        guard let table = state.tables[tid] else { throw EditError("The source table no longer exists.") }
        guard let column = table.columns.first(where: { $0.id == id }), case .number = column.values else {
            throw EditError("Choose a numeric column for the values.")
        }
        return (table, column)
    }

    private static func residualData(for id: UUID, in state: ProjectState) throws -> DiagnosticFigureData {
        guard let derivation = state.derivations[id], case .fit(let fit) = derivation.spec,
            let table = state.tables[fit.input.table],
            let response = table.columns.first(where: { $0.id == fit.input.y }),
            let result = derivation.result
        else { throw EditError("Run a fit before plotting its residuals.") }
        guard derivation.status == .ok, !DerivationEngine.inputsChanged(derivation, in: state) else {
            throw EditError("The fit is out of date. Rerun it before plotting its residuals.")
        }
        let pairs: [(Double, Double)]
        if let samples = result.fitDiagnostics?.samples {
            pairs = zip(samples.x, samples.residuals).filter { $0.0.isFinite && $0.1.isFinite }
        } else {
            pairs = try legacyResiduals(for: derivation, fit: fit, result: result, in: state)
        }
        guard !pairs.isEmpty else { throw EditError("This fit has no usable residuals.") }
        let x = table.columns.first { $0.id == fit.input.x }?.axisTitle ?? "Row number"
        let y = response.unit.isEmpty ? "Residual (observed − fitted)" : "Residual (\(response.unit))"
        return DiagnosticFigureData(xTitle: x, yTitle: y, x: pairs.map(\.0), y: pairs.map(\.1))
    }

    private static func legacyResiduals(
        for derivation: Derivation, fit: FitSpec, result: AnalysisResult, in state: ProjectState
    ) throws -> [(Double, Double)] {
        let input = try DerivationEngine.resolve(state, fit.input, names: derivation.inputNames)
        let (model, names, _) = try DerivationEngine.FitRunner.makeModel(fit.model)
        let parameters = result.parameters.map(\.value)
        guard parameters.count == names.count, parameters.allSatisfy(\.isFinite) else {
            throw EditError("This fit has no usable coefficients.")
        }
        let sigma = try DerivationEngine.FitRunner.weightingSigma(state, fit, input, names: derivation.inputNames)
        return zip(input.x, input.y).enumerated().compactMap { index, pair -> (Double, Double)? in
            let (x, observed) = pair
            if let sigma, sigma.indices.contains(index), !sigma[index].isFinite || sigma[index] <= 0 {
                return nil
            }
            let residual = observed - model.value(x, parameters)
            return x.isFinite && residual.isFinite ? (x, residual) : nil
        }
    }
}

public struct DiagnosticFigureData: Equatable {
    public let xTitle: String
    public let yTitle: String
    public let x: [Double]
    public let y: [Double]
    public var groupLabels: [String] = []
    public var counts: StudyCounts?
}

public struct DiagnosticFigureSource: Codable, Equatable {
    public let request: DiagnosticFigureRequest
    public let tableID: UUID
    let xID: UUID
    let yID: UUID
    let groupLabelID: UUID
    let referenceXID: UUID
    let referenceYID: UUID

    init(request: DiagnosticFigureRequest) {
        self.request = request
        tableID = UUID()
        xID = UUID()
        yID = UUID()
        groupLabelID = UUID()
        referenceXID = UUID()
        referenceYID = UUID()
    }

    public func resolveTable(in state: ProjectState) -> Table? {
        guard let data = try? request.resolve(in: state) else { return nil }
        return table(for: data)
    }

    func table(for data: DiagnosticFigureData) -> Table {
        var columns = [
            Column(id: xID, name: data.xTitle, role: .x, values: .number(data.x)),
            Column(id: yID, name: data.yTitle, values: .number(data.y)),
        ]
        switch request {
        case .groupedBox:
            columns.append(Column(id: groupLabelID, name: data.xTitle, values: .text([""] + data.groupLabels)))
        case .residuals:
            if let lo = data.x.min(), let hi = data.x.max() {
                let endpoints = lo < hi ? [lo, hi] : [lo - 0.5, hi + 0.5]
                columns.append(Column(id: referenceXID, name: data.xTitle, role: .x, values: .number(endpoints)))
                columns.append(Column(id: referenceYID, name: "Zero residual", values: .number([0, 0])))
            }
        case .normalQQ:
            break
        }
        let rows = columns.map { $0.values.count }.max() ?? 0
        for index in columns.indices {
            columns[index].values = DerivationEngine.resized(columns[index].values, count: rows)
        }
        return Table(id: tableID, name: request.title, columns: columns, rowCount: rows)
    }
}

extension ProjectState {
    @discardableResult
    public mutating func addDiagnosticFigure(_ request: DiagnosticFigureRequest) throws -> UUID {
        let data = try request.resolve(in: self)
        let id = try addFigure(name: request.title)
        guard var figure = figures[id], var layer = figure.layers.first else {
            throw EditError("The new figure could not be created.")
        }
        let source = DiagnosticFigureSource(request: request)
        let table = source.table(for: data)
        let kind: SeriesKind = data.groupLabels.isEmpty ? .scatter : .box
        let y = Column(id: source.yID, name: data.yTitle, values: .number(data.y))
        var series = PlotFactory.boundSeries(
            kind: kind, table: table, x: source.xID, y: y, xError: nil, yError: nil, index: 0, theme: .modern)
        if kind == .box {
            series.style.box.groupedByX = true
            layer.bottom.majorStep = 1
            layer.bottom.minorCount = 0
            layer.bottom.labelFormat = .text(table: source.tableID, column: source.groupLabelID)
        }
        if case .residuals = request, let zero = table.columns.first(where: { $0.id == source.referenceYID }) {
            var line = PlotFactory.boundSeries(
                kind: .line, table: table, x: source.referenceXID, y: zero,
                xError: nil, yError: nil, index: 1, theme: .modern)
            line.style.line.dash = .dashed
            line.style.line.color = FigureTheme.modern.ink
            layer.series.append(line)
        }
        layer.series.append(series)
        layer.title = request.title
        layer.bottom.title = data.xTitle
        layer.left.title = data.yTitle
        layer.legend.visible = false
        figure.layers = [layer]
        figure.diagnosticSource = source
        figures[id] = figure
        return id
    }
}
