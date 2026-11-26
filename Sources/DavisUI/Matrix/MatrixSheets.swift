import DavisCore
import SwiftUI

/// Modal sheets for Matrix ▸ Dimensions… and Matrix ▸ Coordinates….
struct MatrixSheets: View {
    let request: MatrixSheet
    let matrixID: UUID
    let project: ProjectModel

    var body: some View {
        switch request {
        case .dimensions:
            MatrixDimensionsSheet(matrixID: matrixID, project: project)
        case .coordinates:
            MatrixCoordinatesSheet(matrixID: matrixID, project: project)
        }
    }
}

private struct MatrixDimensionsSheet: View {
    let matrixID: UUID
    let project: ProjectModel
    @Environment(\.dismiss) private var dismiss

    @State private var rows = 10
    @State private var columns = 10

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.l) {
            Text(String(localized: "Matrix Dimensions"))
                .font(DS.Fonts.dataHeader)
            Form {
                Stepper(
                    String(localized: "Rows: \(rows)"),
                    value: $rows, in: 1...100_000)
                Stepper(
                    String(localized: "Columns: \(columns)"),
                    value: $columns, in: 1...10_000)
            }
            HStack {
                Spacer()
                Button(String(localized: "Cancel")) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(String(localized: "Apply")) {
                    _ = project.perform(String(localized: "Resize Matrix")) {
                        try $0.setMatrixSize(matrix: matrixID, rows: rows, columns: columns)
                    }
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(DS.Space.xl)
        .frame(width: DS.Size.inspector)
        .onAppear {
            if let m = project.state.matrices[matrixID] {
                rows = m.rows
                columns = m.columns
            }
        }
    }
}

private struct MatrixCoordinatesSheet: View {
    let matrixID: UUID
    let project: ProjectModel
    @Environment(\.dismiss) private var dismiss

    @State private var xFrom = "1"
    @State private var xTo = "10"
    @State private var yFrom = "1"
    @State private var yTo = "10"
    @State private var errorMessage = ""

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.l) {
            Text(String(localized: "Matrix Coordinates"))
                .font(DS.Fonts.dataHeader)
            Form {
                TextField(String(localized: "x from"), text: $xFrom)
                TextField(String(localized: "x to"), text: $xTo)
                TextField(String(localized: "y from"), text: $yFrom)
                TextField(String(localized: "y to"), text: $yTo)
            }
            if !errorMessage.isEmpty {
                Text(errorMessage)
                    .font(DS.Fonts.dataMeta)
                    .foregroundStyle(DS.systemRed)
            }
            HStack {
                Spacer()
                Button(String(localized: "Cancel")) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(String(localized: "Apply")) {
                    guard let xf = Double(xFrom), let xt = Double(xTo),
                        let yf = Double(yFrom), let yt = Double(yTo),
                        xf < xt, yf < yt
                    else {
                        errorMessage = String(localized: "Coordinates must increase.")
                        return
                    }
                    _ = project.perform(String(localized: "Set Coordinates")) {
                        try $0.setMatrixCoordinates(
                            matrix: matrixID, xFrom: xf, xTo: xt, yFrom: yf, yTo: yt)
                    }
                    dismiss()
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(DS.Space.xl)
        .frame(width: DS.Size.inspector)
        .onAppear {
            if let m = project.state.matrices[matrixID] {
                let fmt: ColumnFormat = .automatic(significant: 6)
                xFrom = CellFormatter.editable(m.xFrom, format: fmt)
                xTo = CellFormatter.editable(m.xTo, format: fmt)
                yFrom = CellFormatter.editable(m.yFrom, format: fmt)
                yTo = CellFormatter.editable(m.yTo, format: fmt)
            }
        }
    }
}
