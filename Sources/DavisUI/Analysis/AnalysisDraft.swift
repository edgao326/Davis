import DavisCore
import DavisFormula
import DavisNumerics
import Foundation
import Observation

/// Holds uncommitted analysis settings while the user edits the Analysis tab.
@Observable
public final class AnalysisDraft {
    public var derivationID: UUID?
    public var name: String
    public var spec: DerivationSpec
    public var live: Bool = true
    public var addCurveToFigure: Bool = true
    public var targetFigureID: UUID?
    private let targetLayerID: UUID?
    private let xAxis: HorizontalAxis
    private let yAxis: VerticalAxis
    public var customFunctionName: String = "My function"
    public var customFunctions: [CustomFitFunction] = []
    public var lastResult: AnalysisResult?
    public var lastError: String?
    let figureOrigin: AnalysisFigureOrigin?
    private var baseline: Settings

    private struct Settings: Equatable {
        var name: String
        var spec: DerivationSpec
        var live: Bool
        var addCurve: Bool
    }

    private var settings: Settings {
        Settings(name: name, spec: spec, live: live, addCurve: addCurveToFigure)
    }

    var isDirty: Bool { baseline != settings }

    private static let customFunctionsKey = "davis.customFitFunctions"

    public convenience init(
        derivationID: UUID? = nil, name: String, spec: DerivationSpec,
        live: Bool = true, targetFigureID: UUID? = nil, targetLayerID: UUID? = nil,
        xAxis: HorizontalAxis = .bottom, yAxis: VerticalAxis = .left
    ) {
        self.init(
            derivationID: derivationID, name: name, spec: spec, live: live, origin: nil,
            targetFigureID: targetFigureID, targetLayerID: targetLayerID, xAxis: xAxis, yAxis: yAxis)
    }

    init(
        derivationID: UUID? = nil, name: String, spec: DerivationSpec,
        live: Bool = true, origin: AnalysisFigureOrigin?,
        targetFigureID: UUID? = nil, targetLayerID: UUID? = nil,
        xAxis: HorizontalAxis = .bottom, yAxis: VerticalAxis = .left
    ) {
        self.derivationID = derivationID
        self.name = name
        self.spec = spec
        self.live = live
        self.targetFigureID = origin?.id ?? targetFigureID
        self.targetLayerID = origin?.layer ?? targetLayerID
        self.xAxis = xAxis
        self.yAxis = yAxis
        self.figureOrigin = origin
        self.baseline = Settings(name: name, spec: spec, live: live, addCurve: true)
        self.customFunctions = Self.loadCustomFunctions()
    }

    convenience init(
        derivation: Derivation, origin: AnalysisFigureOrigin?,
        xAxis: HorizontalAxis, yAxis: VerticalAxis
    ) {
        self.init(
            derivationID: derivation.id, name: derivation.name, spec: derivation.spec,
            live: derivation.live, origin: origin, xAxis: xAxis, yAxis: yAxis)
        lastResult = derivation.result
        if case .failed(let message) = derivation.status { lastError = message }
    }

    var initialDataRange: DataRange? { baseline.spec.analysisDataRange }

    public static func from(derivation: Derivation, targetFigureID: UUID? = nil) -> AnalysisDraft {
        let draft = AnalysisDraft(
            derivationID: derivation.id, name: derivation.name, spec: derivation.spec,
            live: derivation.live, targetFigureID: targetFigureID)
        draft.lastResult = derivation.result
        if case .failed(let msg) = derivation.status { draft.lastError = msg }
        return draft
    }

    /// Detects parameter names in a custom fit expression: every identifier that
    /// is not `x`, a built-in constant, or a built-in function name, in order of
    /// first appearance.
    public static func detectParameters(in expression: String) -> [String] {
        let reserved: Set<String> = [
            "x", "pi", "PI", "e", "E", "i", "j", "row",
            "sin", "cos", "tan", "asin", "acos", "atan", "atan2",
            "sinh", "cosh", "tanh", "asinh", "acosh", "atanh",
            "exp", "ln", "log", "log10", "log2", "sqrt", "cbrt", "abs",
            "floor", "ceil", "round", "sign", "pow", "min", "max",
            "erf", "erfc", "gamma", "lgamma", "bessel_j0", "bessel_j1",
            "bessel_y0", "bessel_y1", "gauss", "lorentz", "if",
        ]
        var result: [String] = []
        var seen: Set<String> = []
        let chars = Array(expression)
        var idx = 0
        while idx < chars.count {
            let c = chars[idx]
            if c.isLetter || c == "_" {
                let start = idx
                while idx < chars.count && (chars[idx].isLetter || chars[idx].isNumber || chars[idx] == "_") {
                    idx += 1
                }
                let ident = String(chars[start..<idx])
                // Skip scientific notation exponents like 1e-3 (preceded by digit)
                if start > 0 && chars[start - 1].isNumber && (ident == "e" || ident == "E") {
                    continue
                }
                // Skip function calls (followed by '(')
                var look = idx
                while look < chars.count && chars[look] == " " { look += 1 }
                if look < chars.count && chars[look] == "(" { continue }
                if !reserved.contains(ident) && !seen.contains(ident) {
                    seen.insert(ident)
                    result.append(ident)
                }
            } else {
                idx += 1
            }
        }
        return result
    }

    /// Runs the draft on a throwaway copy of `ProjectState` without mutating
    /// the real project state, returning preview curve points and result summary.
    public func computePreview(in state: ProjectState) -> AnalysisPreviewData {
        let figID = targetFigureID ?? UUID()
        if case .study(let study) = spec {
            let preview = state.previewStudy(study)
            let issue = preview.preflight.issues.first
            var data = AnalysisPreviewData(
                figureID: figID, result: preview.result.map { AnalysisResult(title: name, study: $0) },
                errorMessage: preview.error ?? issue.map { "\($0.message) \($0.remedy)" })
            data.studyPreflight = preview.preflight
            return data
        }
        var copy = state
        do {
            let id = try copy.addDerivation(name: name, spec: spec)
            DerivationEngine.update(&copy)
            guard let d = copy.derivations[id] else {
                return AnalysisPreviewData(figureID: figID)
            }
            if case .failed(let msg) = d.status {
                return AnalysisPreviewData(figureID: figID, result: d.result, errorMessage: msg)
            }
            var pts: [(Double, Double)] = []
            if !spec.showsTableOutputOnly, let tableID = d.output.tableID,
                let table = copy.tables[tableID], d.output.columns.count >= 2,
                let xCol = table.columns.first(where: { $0.id == d.output.columns[0] }),
                let yCol = table.columns.first(where: { $0.id == d.output.columns[1] }),
                case .number(let xs) = xCol.values,
                case .number(let ys) = yCol.values
            {
                for (xv, yv) in zip(xs, ys) where xv.isFinite && yv.isFinite {
                    pts.append((xv, yv))
                }
            }
            return AnalysisPreviewData(
                figureID: figID, layerID: targetLayerID, points: pts, result: d.result, xAxis: xAxis, yAxis: yAxis)
        } catch {
            return AnalysisPreviewData(figureID: figID, errorMessage: error.localizedDescription)
        }
    }

    /// Commits the draft into `project`: creates a derivation the first time or
    /// updates the existing derivation on subsequent commits, and optionally adds
    /// the output curve to the target figure.
    @discardableResult
    public func commit(into project: ProjectModel, workspace: WorkspaceModel) -> UUID? {
        var committedID = derivationID
        let draftName = name
        let draftSpec = spec
        let draftLive = live
        let shouldAddCurve = addCurveToFigure && !draftSpec.showsTableOutputOnly
        let figID = targetFigureID

        let outcome = project.perform(draftName) { state in
            let id: UUID
            if let existing = committedID, state.derivations[existing] != nil {
                try state.updateDerivation(existing, spec: draftSpec)
                id = existing
            } else {
                id = try state.addDerivation(name: draftName, spec: draftSpec)
            }
            try state.setLive(id, true)
            committedID = id

            if shouldAddCurve, let fid = figID, let deriv = state.derivations[id],
                let outputTable = deriv.output.tableID, deriv.output.columns.count >= 2,
                let fig = state.figures[fid],
                let layer = fig.layers.first(where: { targetLayerID == nil || $0.id == targetLayerID })
            {
                let xID = deriv.output.columns[0]
                let yID = deriv.output.columns[1]
                let alreadyExists = fig.layers.contains { layer in
                    layer.series.contains { s in
                        if case .columns(let t, _, let y, _, _, _) = s.source {
                            return t == outputTable && y == yID
                        }
                        return false
                    }
                }
                if !alreadyExists {
                    var curve = Series(
                        id: UUID(), label: draftName, kind: .line,
                        source: .columns(
                            table: outputTable, x: xID, y: yID,
                            xError: nil, yError: nil, extra: []))
                    curve.style.line.color = FigureTheme.plain.ink
                    curve.style.line.width = FigureTheme.plain.lineWidth
                    curve.style.symbol.visible = false
                    curve.xAxis = xAxis
                    curve.yAxis = yAxis
                    try state.addSeries(figure: fid, layer: layer.id, series: curve)
                }
            }
            if !draftLive {
                DerivationEngine.update(&state)
                try state.setLive(id, false)
            }
        }

        guard case .success = outcome else { return nil }
        if let id = committedID {
            self.derivationID = id
            if let d = project.state.derivations[id] {
                self.lastResult = d.result
                if case .failed(let msg) = d.status {
                    self.lastError = msg
                } else {
                    self.lastError = nil
                }
            }
            baseline = settings
            workspace.analysisOrigins[id] = figureOrigin
            workspace.analysisPreview = nil
        }
        return committedID
    }

    public func revert(from state: ProjectState) {
        guard let id = derivationID, let d = state.derivations[id] else { return }
        self.name = d.name
        self.spec = d.spec
        self.live = d.live
        self.lastResult = d.result
        if case .failed(let msg) = d.status {
            self.lastError = msg
        } else {
            self.lastError = nil
        }
        addCurveToFigure = baseline.addCurve
        baseline = settings
    }

    public func saveCurrentCustomFunction() {
        guard case .fit(let fit) = spec,
            case .custom(let expr, let params) = fit.model,
            !customFunctionName.trimmingCharacters(in: .whitespaces).isEmpty
        else { return }
        let fn = CustomFitFunction(
            name: customFunctionName.trimmingCharacters(in: .whitespaces),
            expression: expr, parameters: params)
        customFunctions.removeAll { $0.name == fn.name }
        customFunctions.append(fn)
        if let data = try? JSONEncoder().encode(customFunctions) {
            UserDefaults.standard.set(data, forKey: Self.customFunctionsKey)
        }
    }

    private static func loadCustomFunctions() -> [CustomFitFunction] {
        guard let data = UserDefaults.standard.data(forKey: customFunctionsKey),
            let list = try? JSONDecoder().decode([CustomFitFunction].self, from: data)
        else { return [] }
        return list
    }
}
