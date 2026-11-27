import DavisCore
import DavisPlot
import SwiftUI

struct SurfaceFunctionSheet: View {
    let onCreate: (SurfaceFunction) -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var expression = "sin(x)*cos(y)"
    @State private var xFrom = "-3.14"
    @State private var xTo = "3.14"
    @State private var yFrom = "-3.14"
    @State private var yTo = "3.14"
    @State private var errorMessage = ""

    var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.l) {
            Text(String(localized: "Function Surface")).font(DS.Fonts.bodySemibold)
            Form {
                TextField(String(localized: "Expression for z"), text: $expression)
                    .font(DS.Fonts.code)
                TextField(String(localized: "X from"), text: $xFrom)
                TextField(String(localized: "X to"), text: $xTo)
                TextField(String(localized: "Y from"), text: $yFrom)
                TextField(String(localized: "Y to"), text: $yTo)
            }
            .controlSize(.small)
            if !errorMessage.isEmpty {
                Text(errorMessage).font(DS.Fonts.dataMeta).foregroundStyle(DS.systemRed)
            }
            HStack {
                Spacer()
                Button(String(localized: "Cancel")) { dismiss() }
                    .keyboardShortcut(.cancelAction)
                Button(String(localized: "Create")) { create() }
                    .keyboardShortcut(.defaultAction)
            }
        }
        .padding(DS.Space.xl)
        .frame(width: DS.Size.paletteWidth)
    }

    private func create() {
        guard let x0 = Double(xFrom), let x1 = Double(xTo),
            let y0 = Double(yFrom), let y1 = Double(yTo)
        else {
            errorMessage = String(localized: "Enter four numeric range limits.")
            return
        }
        let spec = SurfaceFunction(expression: expression, xFrom: x0, xTo: x1, yFrom: y0, yTo: y1)
        do {
            try spec.validate()
            onCreate(spec)
            dismiss()
        } catch {
            errorMessage = (error as? EditError)?.message
                ?? String(localized: "The expression is not valid. Enter a formula using x and y.")
        }
    }
}
