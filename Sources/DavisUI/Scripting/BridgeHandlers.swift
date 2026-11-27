import DavisCore
import DavisNumerics
import DavisPlot
import Foundation

/// Answers JSON-RPC requests coming from Python against a mutable `ProjectState`
/// working copy (committed in one `perform("Run Script")` when `exec` finishes).
enum BridgeHandlers {
    static func handle(
        method: String,
        params: [String: Any],
        state: inout ProjectState
    ) throws -> Any {
        switch method {
        case "project.list":
            return [
                "tables": state.tables.values.map(\.name).sorted(),
                "matrices": state.matrices.values.map(\.name).sorted(),
                "figures": state.figures.values.map(\.name).sorted(),
                "notes": state.notes.values.map(\.name).sorted(),
            ]

        case "table.read":
            guard let tname = params["table"] as? String,
                let tbl = state.tables.values.first(where: { $0.name == tname })
            else { throw handlerError("Table not found") }
            if let cname = params["column"] as? String {
                guard let col = tbl.columns.first(where: { $0.name == cname }) else {
                    throw handlerError("Column not found: \(cname)")
                }
                if case .number(let vals) = col.values {
                    let jsonVals: [Any] = vals.map { $0.isFinite ? ($0 as Any) : (NSNull() as Any) }
                    return ["values": jsonVals]
                }
                throw handlerError("Column is not numeric: \(cname)")
            }
            return ["columns": tbl.columns.map(\.name), "rowCount": tbl.rowCount]

        case "table.write":
            guard let tname = params["table"] as? String,
                let tbl = state.tables.values.first(where: { $0.name == tname }),
                let cname = params["column"] as? String,
                let rawVals = params["values"] as? [Any]
            else { throw handlerError("Invalid table.write parameters") }
            let nums = rawVals.map { v -> Double in
                if let d = v as? Double { return d }
                if let i = v as? Int { return Double(i) }
                return .nan
            }
            let newRows = max(tbl.rowCount, nums.count)
            state.tables[tbl.id]?.rowCount = newRows
            var padded = nums
            if padded.count < newRows {
                padded.append(contentsOf: repeatElement(.nan, count: newRows - padded.count))
            }
            if let idx = tbl.columns.firstIndex(where: { $0.name == cname }) {
                state.tables[tbl.id]?.columns[idx].values = .number(padded)
                state.tables[tbl.id]?.columns[idx].revision += 1
            } else {
                let col = Column(id: UUID(), name: cname, role: .y, values: .number(padded))
                state.tables[tbl.id]?.columns.append(col)
            }
            // Pad other columns if rowCount grew.
            if let count = state.tables[tbl.id]?.columns.count {
                for c in 0..<count {
                    if case .number(var existing) = state.tables[tbl.id]?.columns[c].values,
                        existing.count < newRows
                    {
                        existing.append(contentsOf: repeatElement(.nan, count: newRows - existing.count))
                        state.tables[tbl.id]?.columns[c].values = .number(existing)
                    }
                }
            }
            return ["ok": true]

        case "table.create":
            guard let name = params["name"] as? String,
                let colMap = params["columns"] as? [String: [Any]]
            else { throw handlerError("Invalid table.create parameters") }
            let roles = params["roles"] as? [String: String] ?? [:]
            let sortedNames = colMap.keys.sorted()
            let rowCount = colMap.values.map(\.count).max() ?? 0
            var columns: [Column] = []
            for cname in sortedNames {
                let raw = colMap[cname] ?? []
                var nums = raw.map { ($0 as? Double) ?? (($0 as? Int).map(Double.init) ?? .nan) }
                if nums.count < rowCount {
                    nums.append(contentsOf: repeatElement(.nan, count: rowCount - nums.count))
                }
                let role = parseRole(roles[cname])
                columns.append(Column(id: UUID(), name: cname, role: role, values: .number(nums)))
            }
            let tid = UUID()
            let table = Table(id: tid, name: name, columns: columns, rowCount: rowCount)
            state.tables[tid] = table
            state.folders[state.rootFolder]?.children.append(.table(tid))
            return ["name": name]

        case "matrix.read":
            guard let mname = params["matrix"] as? String,
                let mat = state.matrices.values.first(where: { $0.name == mname })
            else { throw handlerError("Matrix not found") }
            let matVals: [Any] = mat.values.map { $0.isFinite ? ($0 as Any) : (NSNull() as Any) }
            return [
                "rows": mat.rows,
                "columns": mat.columns,
                "values": matVals,
            ]

        case "matrix.write":
            guard let mname = params["matrix"] as? String,
                let mat = state.matrices.values.first(where: { $0.name == mname }),
                let raw = params["values"] as? [Any]
            else { throw handlerError("Invalid matrix.write parameters") }
            let nums = raw.map { ($0 as? Double) ?? (($0 as? Int).map(Double.init) ?? .nan) }
            if let r = params["rows"] as? Int, let c = params["columns"] as? Int {
                state.matrices[mat.id]?.rows = r
                state.matrices[mat.id]?.columns = c
            }
            state.matrices[mat.id]?.values = nums
            return ["ok": true]

        case "figure.create":
            guard let tname = params["table"] as? String,
                let tbl = state.tables.values.first(where: { $0.name == tname })
            else { throw handlerError("Table not found") }
            let title = (params["title"] as? String) ?? tbl.name
            let kind = parsePlotKind(params["kind"] as? String)
            let xCol = (params["x"] as? String).flatMap { xn in tbl.columns.first { $0.name == xn } }
                ?? tbl.columns.first(where: { $0.role == .x }) ?? tbl.columns.first
            let yCol = (params["y"] as? String).flatMap { yn in tbl.columns.first { $0.name == yn } }
                ?? tbl.columns.first(where: { $0.role == .y }) ?? tbl.columns.dropFirst().first
            guard let yCol else { throw handlerError("No Y column found") }
            var fig = Figure(id: UUID(), name: title, theme: .modern)
            fig.layers[0].title = title
            let s = Series(
                id: UUID(), label: yCol.name, kind: kind,
                source: .columns(table: tbl.id, x: xCol?.id, y: yCol.id, xError: nil, yError: nil, extra: []))
            fig.layers[0].series.append(s)
            state.figures[fig.id] = fig
            state.folders[state.rootFolder]?.children.append(.figure(fig.id))
            return ["name": fig.name]

        case "figure.addSeries":
            guard let fname = params["figure"] as? String,
                let fig = state.figures.values.first(where: { $0.name == fname }),
                let tname = params["table"] as? String,
                let tbl = state.tables.values.first(where: { $0.name == tname })
            else { throw handlerError("Figure or table not found") }
            let kind = parsePlotKind(params["kind"] as? String)
            let xCol = (params["x"] as? String).flatMap { xn in tbl.columns.first { $0.name == xn } }
                ?? tbl.columns.first(where: { $0.role == .x }) ?? tbl.columns.first
            let yCol = (params["y"] as? String).flatMap { yn in tbl.columns.first { $0.name == yn } }
                ?? tbl.columns.first(where: { $0.role == .y }) ?? tbl.columns.dropFirst().first
            guard let yCol else { throw handlerError("No Y column found") }
            let label = (params["label"] as? String) ?? yCol.name
            let s = Series(
                id: UUID(), label: label, kind: kind,
                source: .columns(table: tbl.id, x: xCol?.id, y: yCol.id, xError: nil, yError: nil, extra: []))
            state.figures[fig.id]?.layers[0].series.append(s)
            return ["ok": true]

        case "figure.export":
            guard let fname = params["figure"] as? String,
                let fig = state.figures.values.first(where: { $0.name == fname }),
                let path = params["path"] as? String
            else { throw handlerError("Figure or path missing") }
            let dpi = (params["dpi"] as? Double) ?? 300.0
            let url = URL(fileURLWithPath: path)
            let scene = SceneBuilder.build(fig, data: state)
            switch url.pathExtension.lowercased() {
            case "pdf": try FigureExport.pdf(scene).write(to: url)
            case "svg": try Data(FigureExport.svg(scene).utf8).write(to: url)
            default: try FigureExport.png(scene, dpi: dpi).write(to: url)
            }
            return ["ok": true]

        case "analysis.fit":
            guard let tname = params["table"] as? String,
                let tbl = state.tables.values.first(where: { $0.name == tname })
            else { throw handlerError("Table not found") }
            let xCol = (params["x"] as? String).flatMap { xn in tbl.columns.first { $0.name == xn } }
                ?? tbl.columns.first(where: { $0.role == .x }) ?? tbl.columns.first
            let yCol = (params["y"] as? String).flatMap { yn in tbl.columns.first { $0.name == yn } }
                ?? tbl.columns.first(where: { $0.role == .y }) ?? tbl.columns.dropFirst().first
            guard let xCol, let yCol,
                case .number(let xs) = xCol.values,
                case .number(let ys) = yCol.values
            else { throw handlerError("Numeric X and Y columns required") }
            let modelName = (params["model"] as? String) ?? "linear"
            let order = (params["order"] as? Int) ?? 2
            let builtin = parseModel(modelName, order: order)
            let model = builtin.model()
            let guess = InitialGuess.guess(for: builtin, x: xs, y: ys)
            let result = Fitting.fit(
                FitProblem(x: xs, y: ys, model: model, initial: guess),
                FitOptions(tolerance: 1e-12, maxIterations: 10000, errorScaling: .scaled))
            var paramDict: [String: Double] = [:]
            var errDict: [String: Double] = [:]
            for (idx, pname) in model.parameterNames.enumerated() {
                if idx < result.parameters.count { paramDict[pname] = result.parameters[idx] }
                if idx < result.errors.count { errDict[pname] = result.errors[idx] }
            }
            return [
                "parameters": paramDict,
                "errors": errDict,
                "chi2": result.chi2,
                "dof": result.dof,
                "r2": result.r2,
            ]

        case "results.add":
            let title = (params["title"] as? String) ?? "Python"
            let text = (params["text"] as? String) ?? ""
            let card = ResultCard(
                id: UUID(), derivation: nil, title: title,
                result: AnalysisResult(title: title, message: text),
                createdAt: Date())
            state.results.insert(card, at: 0)
            return ["ok": true]

        default:
            throw handlerError("Unknown method: \(method)")
        }
    }

    private static func handlerError(_ message: String) -> NSError {
        NSError(domain: "DavisBridge", code: 1, userInfo: [NSLocalizedDescriptionKey: message])
    }

    private static func parseRole(_ raw: String?) -> ColumnRole {
        switch raw?.lowercased() {
        case "x": return .x
        case "y": return .y
        case "z": return .z
        case "xerr", "xerror": return .xError
        case "yerr", "yerror": return .yError
        case "label": return .label
        case "none": return .none
        default: return .y
        }
    }

    private static func parsePlotKind(_ raw: String?) -> SeriesKind {
        switch raw?.lowercased() {
        case "line": return .line
        case "linesymbol", "line+symbol": return .lineSymbol
        case "spline": return .spline
        case "columns", "column": return .columns
        case "bars", "bar": return .bars
        case "area": return .area
        case "histogram": return .histogram
        case "box": return .box
        default: return .scatter
        }
    }

    private static func parseModel(_ raw: String, order: Int) -> BuiltinModel {
        switch raw.lowercased() {
        case "linear": return .linear
        case "polynomial", "poly": return .polynomial(order: order)
        case "exp_growth", "expgrowth": return .expGrowth
        case "exp_decay", "exp_decay1", "expdecay1": return .expDecay1
        case "exp_decay2", "expdecay2": return .expDecay2
        case "exp_decay3", "expdecay3": return .expDecay3
        case "boltzmann": return .boltzmann
        case "gauss", "gaussian": return .gauss
        case "gauss_amp", "gaussamp": return .gaussAmp
        case "lorentz", "lorentzian": return .lorentz
        default: return .linear
        }
    }
}
