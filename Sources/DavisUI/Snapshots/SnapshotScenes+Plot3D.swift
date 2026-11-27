import DavisCore
import SwiftUI

extension SnapshotScenes {
    static func plot3DScene(_ name: String) -> (AnyView, CGSize)? {
        var state = ProjectState()
        let source: Plot3DSource
        let title: String
        switch name {
        case "3d-function":
            title = "Function Surface"
            source = .function(SurfaceFunction(
                expression: "sin(x)*cos(y)", xFrom: -3, xTo: 3, yFrom: -3, yTo: 3))
        case "3d-matrix":
            title = "Matrix Surface"
            guard let id = try? state.addMatrix(name: "Height Map", rows: 25, columns: 25) else { return nil }
            let samples = (0..<625).map { index -> Double in
                let x = Double(index % 25 - 12) / 6
                let y = Double(index / 25 - 12) / 6
                return exp(-x * x - y * y)
            }
            state.matrices[id]?.values = samples
            source = .matrix(id)
        case "3d-scatter", "3d-line", "3d-bars":
            let style = XYZPlotStyle(rawValue: String(name.dropFirst(3))) ?? .scatter
            title = "XYZ \(style.rawValue.capitalized)"
            guard let id = try? state.addTable(name: "Trajectory", rows: 36, columns: 3),
                var table = state.tables[id]
            else { return nil }
            let t = (0..<36).map { Double($0) / 4 }
            table.columns[0].name = "East"
            table.columns[1].name = "North"
            table.columns[2].name = "Height"
            table.columns[0].values = .number(t.map(cos))
            table.columns[1].values = .number(t.map(sin))
            table.columns[2].values = .number(t)
            state.tables[id] = table
            source = .columns(
                table: id, x: table.columns[0].id, y: table.columns[1].id, z: table.columns[2].id, style: style)
        default:
            return nil
        }
        guard let id = try? state.addFigure(name: title) else { return nil }
        state.figures[id]?.plot3D = Plot3D(source: source)
        var workspace = WorkspaceState()
        workspace.panes = [.init(tabs: [.figure(id)], activeTab: .figure(id))]
        workspace.inspectorVisible = true
        workspace.expandedNodes = [state.rootFolder]
        let document = DavisDocument(state: state, workspace: workspace)
        document.workspace.selection = .figure(id)
        return (AnyView(ProjectWindow(document: document)), minSize)
    }
}
