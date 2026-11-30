import DavisCore
import DavisPlot
import SwiftUI

private enum TickLabelKind: CaseIterable {
    case automatic, decimal, scientific, date, month, weekday, text

    init(_ format: AxisLabelFormat) {
        switch format {
        case .automatic: self = .automatic
        case .decimal: self = .decimal
        case .scientific: self = .scientific
        case .date: self = .date
        case .month: self = .month
        case .weekday: self = .weekday
        case .text: self = .text
        }
    }

    var title: String {
        switch self {
        case .automatic: return String(localized: "Automatic")
        case .decimal: return String(localized: "Decimal")
        case .scientific: return String(localized: "Scientific")
        case .date: return String(localized: "Date and time")
        case .month: return String(localized: "Month")
        case .weekday: return String(localized: "Weekday")
        case .text: return String(localized: "From text column")
        }
    }

    func format(textColumn: AxisLabelFormat?) -> AxisLabelFormat {
        switch self {
        case .automatic: return .automatic
        case .decimal: return .decimal(2)
        case .scientific: return .scientific(2)
        case .date: return .date("")
        case .month: return .month
        case .weekday: return .weekday
        case .text: return textColumn ?? .automatic
        }
    }
}

struct AxisTickInspector: View {
    let axis: DavisCore.Axis
    let tables: [DavisCore.Table]
    let edit: (String, String?, (inout DavisCore.Axis) -> Void) -> Void
    @State private var majorStepText = ""
    @FocusState private var majorStepFocused: Bool

    init(axis: DavisCore.Axis, project: ProjectModel, figureID: UUID, layerID: UUID, edge: AxisPosition) {
        self.axis = axis
        tables = Array(project.state.tables.values)
        edit = { title, coalesce, update in
            _ = project.perform(title, coalesce: coalesce) { state in
                try state.updateAxis(figure: figureID, layer: layerID, edge: edge, update)
            }
        }
    }

    private var majorStepFormat: FloatingPointFormatStyle<Double> {
        .number.precision(.significantDigits(1...12))
    }

    func commitMajorStep(_ text: String) {
        guard let value = try? majorStepFormat.parseStrategy.parse(text),
            value.isFinite, value >= 0 else { return }
        let step = value > 0 ? value : nil
        guard axis.majorStep != step else { return }
        edit(String(localized: "Change Major Tick Step"), nil) { $0.majorStep = step }
    }

    private var textColumns: [(name: String, format: AxisLabelFormat)] {
        tables.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }.flatMap { table in
            table.columns.compactMap { column in
                guard case .text = column.values else { return nil }
                return ("\(table.name): \(column.name)", .text(table: table.id, column: column.id))
            }
        }
    }

    var body: some View {
        let kind = TickLabelKind(axis.labelFormat)
        FigureInspectorGroup(title: String(localized: "Ticks and Labels")) {
            LabeledRow(String(localized: "Direction")) {
                Picker("", selection: binding(\.tickDirection, String(localized: "Change Tick Direction"))) {
                    Text(String(localized: "Out")).tag(TickDirection.out)
                    Text(String(localized: "In")).tag(TickDirection.in)
                    Text(String(localized: "Both")).tag(TickDirection.both)
                    Text(String(localized: "None")).tag(TickDirection.none)
                }.labelsHidden()
            }
            if axis.scale == .linear, kind != .date {
                spacingControls
            }
            Toggle(String(localized: "Show tick labels"), isOn: binding(\.labelsVisible, String(localized: "Toggle Tick Labels")))
            if axis.labelsVisible {
                labelControls(kind)
            }
        }
        .controlSize(.small)
    }

    private var spacingControls: some View {
        Group {
            LabeledRow(String(localized: "Major step")) {
                TextField(String(localized: "Major step"), text: $majorStepText)
                    .multilineTextAlignment(.trailing)
                    .monospacedDigit()
                    .focused($majorStepFocused)
                    .onSubmit { majorStepFocused = false }
                    .onChange(of: axis.majorStep, initial: true) {
                        if !majorStepFocused { majorStepText = (axis.majorStep ?? 0).formatted(majorStepFormat) }
                    }
                    .onChange(of: majorStepFocused) { wasFocused, isFocused in
                        guard wasFocused, !isFocused else { return }
                        let storedText = (axis.majorStep ?? 0).formatted(majorStepFormat)
                        if majorStepText != storedText { commitMajorStep(majorStepText) }
                        majorStepText = storedText
                    }
            }
            .help(String(localized: "Enter 0 for automatic spacing."))
            LabeledRow(String(localized: "Minor ticks")) {
                Picker("", selection: binding(\.minorCount, String(localized: "Change Minor Tick Count"))) {
                    Text(String(localized: "Automatic")).tag(Int?.none)
                    ForEach(0...10, id: \.self) { Text($0.formatted()).tag(Optional($0)) }
                    if let count = axis.minorCount, !(0...10).contains(count) {
                        Text(count.formatted()).tag(Optional(count))
                    }
                }.labelsHidden()
            }
        }
    }

    private func labelControls(_ kind: TickLabelKind) -> some View {
        let columns = textColumns
        return Group {
            LabeledRow(String(localized: "Label format")) {
                Picker("", selection: Binding(
                    get: { kind },
                    set: { kind in
                        edit(String(localized: "Change Tick Label Format"), nil) {
                            $0.labelFormat = kind.format(textColumn: columns.first?.format)
                        }
                    }
                )) {
                    ForEach(TickLabelKind.allCases, id: \.self) { choice in
                        if choice != .text || !columns.isEmpty || kind == .text {
                            Text(choice.title).tag(choice)
                        }
                    }
                }.labelsHidden()
            }
            switch axis.labelFormat {
            case .decimal(let places), .scientific(let places):
                LabeledRow(String(localized: "Places")) {
                    Stepper(places.formatted(), value: Binding(
                        get: { places },
                        set: { places in
                            edit(String(localized: "Change Tick Label Precision"), nil) {
                                $0.labelFormat = kind == .decimal ? .decimal(places) : .scientific(places)
                            }
                        }
                    ), in: 0...12)
                }
            case .date(let pattern):
                LabeledRow(String(localized: "Date pattern")) {
                    TextField(String(localized: "Automatic"), text: Binding(
                        get: { pattern },
                        set: { pattern in
                            edit(String(localized: "Change Tick Date Pattern"), "axis-date-pattern") {
                                $0.labelFormat = .date(pattern)
                            }
                        }
                    ))
                }
            case .text:
                LabeledRow(String(localized: "Label column")) {
                    let selected = columns.firstIndex(where: { $0.format == axis.labelFormat })
                    Picker("", selection: Binding(
                        get: { selected },
                        set: { index in
                            guard let index, columns.indices.contains(index) else { return }
                            edit(String(localized: "Change Tick Label Column"), nil) {
                                $0.labelFormat = columns[index].format
                            }
                        }
                    )) {
                        ForEach(columns.indices, id: \.self) { index in
                            Text(columns[index].name).tag(Optional(index))
                        }
                        if selected == nil {
                            Text(String(localized: "Unavailable")).tag(Int?.none)
                        }
                    }.labelsHidden()
                }
            default: EmptyView()
            }
            LabeledRow(String(localized: "Rotation")) {
                Stepper(axis.labelRotation.formatted() + "°",
                    value: binding(\.labelRotation, String(localized: "Rotate Tick Labels")),
                    in: -90...90, step: 15)
            }
        }
    }

    private func binding<Value>(
        _ path: WritableKeyPath<DavisCore.Axis, Value>, _ title: String
    ) -> Binding<Value> {
        Binding(get: { axis[keyPath: path] }, set: { value in edit(title, nil) { $0[keyPath: path] = value } })
    }
}
