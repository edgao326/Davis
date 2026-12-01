import DavisCore
import DavisIO
import Foundation

/// "Do It for Me" actions for the measurement-to-report lab tutorial.
extension TutorialActions {
    static let labActions: Set<String> = [
        "importCoolingLab",
        "setLabErrorRole",
        "plotLabScatter",
        "setLabAxisTitles",
        "fitCoolingCurve",
        "writeLabConclusion",
    ]

    static func performLab(
        _ name: String,
        stepTitle: String,
        project: ProjectModel,
        workspace: WorkspaceModel,
        events: inout SessionEvents
    ) -> Bool {
        switch name {
        case "importCoolingLab":
            guard let url = SampleCatalog.sampleDataURL(named: "cooling-lab.csv"),
                let raw = try? Data(contentsOf: url),
                let imported = try? TextImporter.read(raw, options: TextImporter.detect(raw))
            else { return false }
            var tid = UUID()
            _ = project.perform(stepTitle) { state in
                let table = Table(
                    id: UUID(), name: "cooling-lab",
                    columns: imported.columns.map(\.column), rowCount: imported.rowCount)
                tid = table.id
                state.tables[tid] = table
                state.folders[state.rootFolder]?.children.append(.table(tid))
            }
            events.importedTable = true
            workspace.open(.table(tid), state: project.state)
            return true

        case "setLabErrorRole":
            guard let table = labTable(project.state), table.columns.count >= 3 else { return false }
            let index = table.columns.firstIndex { $0.name.hasPrefix("dT") } ?? 2
            _ = project.perform(stepTitle) { state in
                state.tables[table.id]?.columns[index].role = .yError
            }
            return true

        case "plotLabScatter":
            guard let table = labTable(project.state), table.columns.count >= 2 else { return false }
            var fid = UUID()
            _ = project.perform(stepTitle) { state in
                var fig = PlotFactory.figure(
                    kind: .scatter, table: table, columns: table.columns.map(\.id), theme: .modern)
                fig.name = labFigureName
                fid = fig.id
                state.figures[fid] = fig
                state.folders[state.rootFolder]?.children.append(.figure(fid))
            }
            workspace.open(.figure(fid), state: project.state)
            return true

        case "setLabAxisTitles":
            guard let fid = project.state.figures.keys.first else { return false }
            _ = project.perform(stepTitle) { state in
                state.figures[fid]?.layers[0].bottom.title = "Time (s)"
                state.figures[fid]?.layers[0].left.title = "Temperature (°C)"
            }
            return true

        case "fitCoolingCurve":
            guard let table = labTable(project.state), table.columns.count >= 2,
                let yErr = table.columns.first(where: { $0.role == .yError })
            else { return false }
            var spec = FitSpec(
                input: DataRange(
                    table: table.id, x: table.columns[0].id, y: table.columns[1].id, yError: yErr.id),
                model: .expDecay(order: 1))
            spec.weighting = .yError
            spec.residuals = true
            _ = project.perform(stepTitle) { state in
                let did = try state.addDerivation(name: "Cooling fit", spec: .fit(spec))
                DerivationEngine.update(&state)
                guard let output = state.derivations[did]?.output, output.columns.count >= 2,
                    let fid = state.figures.values.first(where: { $0.name == labFigureName })?.id
                else { return }
                state.figures[fid]?.layers[0].series.append(Series(
                    id: UUID(), label: "Exponential decay fit", kind: .line,
                    source: .columns(
                        table: output.table, x: output.columns[0], y: output.columns[1],
                        xError: nil, yError: nil, extra: [])))
            }
            return true

        case "writeLabConclusion":
            var nid = UUID()
            _ = project.perform(stepTitle) { state in
                nid = try state.addNote(name: "Conclusion")
                try state.setNoteText(note: nid, text: labConclusionTemplate)
            }
            workspace.open(.note(nid), state: project.state)
            return true

        default:
            return false
        }
    }

    static let labConclusionTemplate = """
        Method: exponential decay fit, y0 + A·exp(−t/τ), weighted by the thermometer uncertainty dT = 0.5 °C.

        Data: 20 of 21 readings used; the reading at 330 s is missing.

        Result: room temperature y0 = … ± … °C and time constant τ = … ± … s.

        Check: the residuals are scattered evenly around zero / show a pattern.

        Conclusion: the readings are consistent with Newton's law of cooling, with τ = … ± … s. This supports the model for this beaker; it does not prove it.
        """

    private static let labFigureName = "Temperature vs time"

    private static func labTable(_ state: ProjectState) -> Table? {
        state.tables.values.first { $0.name == "cooling-lab" }
    }
}
