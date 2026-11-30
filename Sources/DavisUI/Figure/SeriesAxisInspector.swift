import DavisCore
import SwiftUI

extension FigureSeriesInspectorSection {
    @ViewBuilder func seriesAxisSettings(layer: Layer, series: Series) -> some View {
        if series.kind != .pie {
            FigureInspectorGroup(title: String(localized: "Axis Assignment")) {
                LabeledRow(String(localized: "Horizontal")) {
                    Picker(String(localized: "Horizontal axis"), selection: Binding(
                        get: { series.xAxis }, set: { assignAxes(layer, series, x: $0, y: series.yAxis) }
                    )) {
                        Text(String(localized: "Bottom")).tag(HorizontalAxis.bottom)
                        Text(String(localized: "Top")).tag(HorizontalAxis.top)
                    }.labelsHidden()
                }
                LabeledRow(String(localized: "Vertical")) {
                    Picker(String(localized: "Vertical axis"), selection: Binding(
                        get: { series.yAxis }, set: { assignAxes(layer, series, x: series.xAxis, y: $0) }
                    )) {
                        Text(String(localized: "Left")).tag(VerticalAxis.left)
                        Text(String(localized: "Right")).tag(VerticalAxis.right)
                    }.labelsHidden()
                }
            }
        }
    }

    private func assignAxes(_ layer: Layer, _ series: Series, x: HorizontalAxis, y: VerticalAxis) {
        _ = project.perform(String(localized: "Assign Series Axes")) { state in
            try state.assignSeriesAxes(figure: figureID, layer: layer.id, series: series.id, x: x, y: y)
        }
    }
}
