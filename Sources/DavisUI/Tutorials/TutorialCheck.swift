import DavisCore
import Foundation

/// Lifetime window events observed by tutorial checks.
public struct SessionEvents: Equatable {
    public var importedTable: Bool
    public var exportedFigure: Bool

    public init(importedTable: Bool = false, exportedFigure: Bool = false) {
        self.importedTable = importedTable
        self.exportedFigure = exportedFigure
    }
}

/// Pure predicates for tutorial step completion checks
/// `(ProjectState, WorkspaceState, SessionEvents) -> Bool`.
public enum TutorialChecker {
    public static let knownKinds: Set<String> = [
        "manual",
        "itemExists",
        "tableHasNumbers",
        "figureHasSeries",
        "axisTitlesSet",
        "figureTitleSet",
        "figureExported",
        "tableImported",
        "functionSeriesExists",
        "tableHasRows",
        "columnHasFormula",
        "formulaColumns",
        "seriesHasErrorBars",
        "analysisExists",
        "fitUsesWeighting",
        "figureSizeIs",
        "columnHasRole",
    ]

    public static func evaluate(
        _ spec: TutorialCheckSpec,
        state: ProjectState,
        workspace: WorkspaceState,
        events: SessionEvents
    ) -> Bool {
        switch spec.kind {
        case "manual":
            return false

        case "itemExists":
            switch spec.arg {
            case "table": return !state.tables.isEmpty
            case "figure": return !state.figures.isEmpty
            case "matrix": return !state.matrices.isEmpty
            case "note": return !state.notes.isEmpty
            default: return false
            }

        case "tableHasNumbers":
            let neededCols = spec.columns ?? 2
            let neededRows = spec.count ?? 1
            return state.tables.values.contains { table in
                let populatedCols = table.columns.filter { col in
                    guard case .number(let vals) = col.values else { return false }
                    return vals.filter { $0.isFinite }.count >= neededRows
                }
                return populatedCols.count >= neededCols
            }

        case "figureHasSeries":
            guard let target = spec.arg else { return false }
            return state.figures.values.contains { fig in
                fig.layers.contains { layer in
                    layer.series.contains { $0.kind.rawValue == target }
                }
            }

        case "axisTitlesSet":
            return state.figures.values.contains { fig in
                fig.layers.contains { layer in
                    !layer.bottom.title.trimmingCharacters(in: .whitespaces).isEmpty
                        && !layer.left.title.trimmingCharacters(in: .whitespaces).isEmpty
                }
            }

        case "figureTitleSet":
            return state.figures.values.contains { fig in
                fig.layers.contains { layer in
                    !layer.title.trimmingCharacters(in: .whitespaces).isEmpty
                }
            }

        case "figureExported":
            return events.exportedFigure

        case "tableImported":
            return events.importedTable

        case "functionSeriesExists":
            return state.figures.values.contains { fig in
                fig.layers.contains { layer in
                    layer.series.contains {
                        if case .function = $0.source { return true }
                        return false
                    }
                }
            }

        case "tableHasRows":
            let target = spec.count ?? 1
            return state.tables.values.contains { $0.rowCount >= target }

        case "columnHasFormula":
            return state.derivations.values.contains { deriv in
                if case .columnFormula = deriv.spec { return true }
                return false
            }

        case "formulaColumns":
            let target = spec.count ?? 2
            let count = state.derivations.values.filter { deriv in
                if case .columnFormula = deriv.spec { return true }
                return false
            }.count
            return count >= target

        case "seriesHasErrorBars":
            return state.figures.values.contains { fig in
                fig.layers.contains { layer in
                    layer.series.contains { series in
                        if case .columns(_, _, _, let xErr, let yErr, _) = series.source {
                            return xErr != nil || yErr != nil
                        }
                        return false
                    }
                }
            }

        case "analysisExists":
            guard let kind = spec.arg else { return false }
            return state.derivations.values.contains { deriv in
                switch (kind, deriv.spec) {
                case ("fit", .fit): return true
                case ("fft", .fft): return true
                case ("fftFilter", .fftFilter): return true
                case ("smooth", .smooth): return true
                default: return false
                }
            }

        case "fitUsesWeighting":
            return state.derivations.values.contains { deriv in
                if case .fit(let spec) = deriv.spec, spec.weighting != .none {
                    return true
                }
                return false
            }

        case "columnHasRole":
            guard let raw = spec.arg, let role = ColumnRole(rawValue: raw) else { return false }
            return state.tables.values.contains { table in
                table.columns.contains { $0.role == role }
            }

        case "figureSizeIs":
            guard spec.arg == "singleColumn" else { return false }
            let targetW = FigureSizePreset.singleColumn.width
            let targetH = FigureSizePreset.singleColumn.height
            return state.figures.values.contains { fig in
                abs(fig.width - targetW) < 1.0 && abs(fig.height - targetH) < 1.0
            }

        default:
            return false
        }
    }
}
