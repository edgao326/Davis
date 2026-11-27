import DavisCore
import DavisPlot
import SwiftUI

struct Plot3DInspector: View {
    let figureID: UUID
    let project: ProjectModel

    var body: some View {
        let _ = project.revision
        if let plot = project.state.figures[figureID]?.plot3D {
            ScrollView {
                VStack(alignment: .leading, spacing: DS.Space.m) {
                    Text(String(localized: "3D Plot")).font(DS.Fonts.section)
                    axisTitle(String(localized: "X label"), key: \.xTitle)
                    axisTitle(String(localized: "Y label"), key: \.yTitle)
                    axisTitle(String(localized: "Z label"), key: \.zTitle)
                    InspectorRow(label: String(localized: "Color map")) {
                        Picker(String(localized: "Color map"), selection: binding(\.colorMap.name, fallback: plot.colorMap.name)) {
                            ForEach(ColorMaps.allNames, id: \.self) { name in
                                Text(name == "blueRed" ? String(localized: "Blue–red") : name.capitalized).tag(name)
                            }
                        }
                        .labelsHidden()
                    }
                    InspectorRow(label: String(localized: "Axes")) {
                        Toggle(String(localized: "Show axes"), isOn: binding(\.showsAxes, fallback: true))
                            .toggleStyle(.checkbox)
                    }
                    InspectorRow(label: String(localized: "Legend")) {
                        Toggle(String(localized: "Show color scale"), isOn: binding(\.showsColorLegend, fallback: true))
                            .toggleStyle(.checkbox)
                    }
                }
                .padding(DS.Space.m)
            }
        }
    }

    private func axisTitle(_ label: String, key: WritableKeyPath<Plot3D, String?>) -> some View {
        let value = binding(key, fallback: nil)
        return InspectorRow(label: label) {
            TextField(label, text: Binding(
                get: { value.wrappedValue ?? "" },
                set: { value.wrappedValue = $0.isEmpty ? nil : $0 }
            ), prompt: Text(String(localized: "Automatic")))
                .labelsHidden()
        }
    }

    private func binding<T>(_ key: WritableKeyPath<Plot3D, T>, fallback: T) -> Binding<T> {
        Binding(
            get: { project.state.figures[figureID]?.plot3D?[keyPath: key] ?? fallback },
            set: { value in
                _ = project.perform(String(localized: "Format 3D Plot")) { state in
                    state.figures[figureID]?.plot3D?[keyPath: key] = value
                    state.figures[figureID]?.revision &+= 1
                }
            })
    }
}
