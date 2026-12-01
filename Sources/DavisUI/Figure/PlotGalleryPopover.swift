import DavisCore
import SwiftUI

/// Plot gallery popover: grouped vector glyphs + live PlotFactory mapping sentence (UI §8.5, part-3 M6).
public struct PlotGalleryView: View {
    public let table: DavisCore.Table?
    public let selectedColumns: [Int]
    public let onPick: (SeriesKind) -> Void
    let onDecayFit: (() -> Void)?
    var diagnosticContext: CommandContext?
    @State private var diagnosticDraft: DiagnosticPlotDraft?

    public init(
        table: DavisCore.Table?, selectedColumns: [Int], onDecayFit: (() -> Void)? = nil,
        onPick: @escaping (SeriesKind) -> Void
    ) {
        self.table = table
        self.selectedColumns = selectedColumns
        self.onDecayFit = onDecayFit
        self.onPick = onPick
    }

    private static let sections: [(String, [(SeriesKind, String)])] = [
        ("XY", [
            (.line, "Line"), (.scatter, "Scatter"), (.lineSymbol, "Line + Symbol"),
            (.spline, "Spline"), (.stepsVertical, "Steps (V)"), (.stepsHorizontal, "Steps (H)"),
            (.dropLines, "Drop Lines"),
        ]),
        ("Bars & Area", [
            (.columns, "Columns"), (.bars, "Bars"), (.area, "Area"),
        ]),
        ("Statistical & Specialized", [
            (.histogram, "Histogram"), (.box, "Box"), (.pie, "Pie"),
            (.vectorsXYXY, "Vectors XYXY"), (.vectorsXYAM, "Vectors XYAM"),
        ]),
        ("Matrix", [
            (.heatmap, "Heatmap"), (.contour, "Contour"), (.contourFilled, "Filled Contour"),
        ]),
    ]

    public var mappingSentence: String {
        guard let table else {
            return String(localized: "Select a table or columns to plot.")
        }
        let colIDs: [UUID]
        if selectedColumns.isEmpty {
            colIDs = table.columns.filter { $0.role == .y }.map(\.id)
        } else {
            colIDs = selectedColumns.compactMap { idx in
                table.columns.indices.contains(idx) ? table.columns[idx].id : nil
            }
        }
        return PlotFactory.mappingDescription(table: table, columns: colIDs)
    }

    public var body: some View {
        if let context = diagnosticContext, diagnosticDraft != nil || table == nil {
            VStack(alignment: .leading, spacing: DS.Space.m) {
                if diagnosticDraft != nil, table != nil {
                    Button("Back to Plot Gallery", systemImage: "chevron.left") { diagnosticDraft = nil }
                }
                if let binding = Binding($diagnosticDraft) {
                    DiagnosticPlotMapping(draft: binding, state: context.state) {
                        if DiagnosticPlotDraft.create($0, context: context) {
                            context.workspace.plotGalleryPresented = false
                        }
                    }
                }
            }
            .padding(DS.Space.l)
            .frame(width: DS.Size.inspectorMax)
            .background(DS.windowBackground)
            .onAppear {
                if diagnosticDraft == nil {
                    diagnosticDraft = makeDiagnosticDraft(context)
                }
            }
        } else {
            gallery
        }
    }

    private var gallery: some View {
        VStack(alignment: .leading, spacing: DS.Space.m) {
            if let context = diagnosticContext {
                Button("Statistical & Diagnostic Plots…", systemImage: "chart.xyaxis.line") {
                    diagnosticDraft = makeDiagnosticDraft(context)
                }
            }
            if let onDecayFit {
                Button(action: onDecayFit) {
                    Label(String(localized: "Scatter + Exponential Decay Fit"), systemImage: "waveform.path")
                }
            }
            ForEach(Self.sections, id: \.0) { sectionTitle, items in
                VStack(alignment: .leading, spacing: DS.Space.xs) {
                    Text(sectionTitle)
                        .font(DS.Fonts.section)
                        .foregroundStyle(DS.secondaryLabel)
                    LazyVGrid(
                        columns: Array(repeating: GridItem(.fixed(84), spacing: DS.Space.s), count: 3),
                        spacing: DS.Space.s
                    ) {
                        ForEach(items, id: \.0) { kind, name in
                            Button {
                                onPick(kind)
                            } label: {
                                VStack(spacing: DS.Space.xs) {
                                    PlotTypeGlyph(kind: kind)
                                    Text(name)
                                        .font(DS.Fonts.status)
                                        .lineLimit(1)
                                }
                                .frame(width: 80, height: 56)
                                .background(DS.controlBackground)
                                .clipShape(RoundedRectangle(cornerRadius: 6))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 6)
                                        .stroke(DS.separator, lineWidth: 1))
                            }
                            .buttonStyle(.plain)
                            .disabled(!canCreate(kind))
                            .help(plotHelp(kind, name: name))
                        }
                    }
                }
            }

            Divider()

            Text(mappingSentence)
                .font(DS.Fonts.status)
                .foregroundStyle(DS.secondaryLabel)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(DS.Space.l)
        .frame(width: 300)
        .background(DS.windowBackground)
    }

    private func makeDiagnosticDraft(_ context: CommandContext) -> DiagnosticPlotDraft {
        DiagnosticPlotDraft(table: table, selection: context.workspace.tableSelection,
            fitIDs: DiagnosticPlotDraft.availableFits(in: context.state, for: context.activeItem))
    }

    private func canCreate(_ kind: SeriesKind) -> Bool {
        guard kind == .vectorsXYXY || kind == .vectorsXYAM else { return true }
        guard let table else { return false }
        let ids = CommandDefinitions.selectedPlotColumns(in: table, indices: selectedColumns)
        return PlotFactory.vectorColumns(table: table, columns: ids) != nil
    }

    private func plotHelp(_ kind: SeriesKind, name: String) -> String {
        switch kind {
        case .vectorsXYXY: return String(localized: "Select four numeric columns: start X, start Y, end X, end Y.")
        case .vectorsXYAM: return String(localized: "Select four numeric columns: X, Y, angle in radians, magnitude.")
        case .stepsVertical: return String(localized: "Vertical Steps")
        case .stepsHorizontal: return String(localized: "Horizontal Steps")
        default: return name
        }
    }
}
