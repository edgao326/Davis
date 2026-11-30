import DavisCore
import DavisPlot
import SwiftUI

extension FigureSeriesInspectorSection {
    @ViewBuilder func histogramSettings(for series: Series) -> some View {
        if series.kind == .histogram {
            HistogramBinsInspector(series: series, data: project.state) { options in
                editSeries(String(localized: "Change Histogram Bins")) { $0.style.histogram = options }
            }.id(series.id)
        }
    }
}

struct HistogramBinsDraft {
    var begin: Double
    var end: Double
    var width: Double

    init(_ options: HistogramOptions) {
        begin = options.begin
        end = options.end
        width = options.binSize
    }

    var options: HistogramOptions? {
        var result = HistogramOptions()
        result.automatic = false
        result.begin = begin
        result.end = end
        result.binSize = width
        return result.hasValidManualRange ? result : nil
    }
}

struct HistogramBinsInspector: View {
    let options: HistogramOptions
    let resolvedBins: () -> [HistogramBin]
    let onApply: (HistogramOptions) -> Void
    @State private var draft: HistogramBinsDraft

    init(series: Series, data: ProjectState, onApply: @escaping (HistogramOptions) -> Void) {
        options = series.style.histogram
        resolvedBins = { HistogramGeometry.bins(for: series, data: data) }
        self.onApply = onApply
        _draft = State(initialValue: HistogramBinsDraft(options))
    }

    var body: some View {
        FigureInspectorGroup(title: String(localized: "Histogram Bins")) {
            Toggle(String(localized: "Automatic bins"), isOn: Binding(
                get: { options.automatic }, set: setAutomatic
            ))
            .controlSize(.small)
            if !options.automatic {
                numberRow(String(localized: "Start"), value: $draft.begin)
                numberRow(String(localized: "End"), value: $draft.end)
                numberRow(String(localized: "Bin width"), value: $draft.width)
                if draft.options == nil {
                    Text(String(localized: "Enter increasing bounds and a positive width for at most \(HistogramOptions.maximumBinCount) bins."))
                        .font(DS.Fonts.status)
                        .foregroundStyle(DS.secondaryLabel)
                }
                Button(String(localized: "Apply Bins")) {
                    if let manual = draft.options { onApply(manual) }
                }
                .controlSize(.small)
                .disabled(draft.options == nil || draft.options == options)
            }
        }
        .onChange(of: options) { _, updated in draft = HistogramBinsDraft(updated) }
    }

    private func numberRow(_ label: String, value: Binding<Double>) -> some View {
        LabeledRow(label) {
            TextField(label, value: value, format: .number.precision(.significantDigits(1...12)))
                .labelsHidden()
                .multilineTextAlignment(.trailing)
                .monospacedDigit()
                .controlSize(.small)
        }
    }

    private func setAutomatic(_ automatic: Bool) {
        var updated = options
        updated.automatic = automatic
        if !automatic {
            let bins = resolvedBins()
            if let first = bins.first, let last = bins.last {
                updated.begin = first.left
                updated.end = last.right
                updated.binSize = first.right - first.left
            }
        }
        onApply(updated)
    }
}
