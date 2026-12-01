import DavisNumerics
import Foundation

public struct SampleDescriptor: Equatable, Identifiable {
    public let id: String
    public let title: String
    public let tag: String
    public let summary: String
    public let seed: UInt64

    public init(id: String, title: String, tag: String, summary: String, seed: UInt64) {
        self.id = id
        self.title = title
        self.tag = tag
        self.summary = summary
        self.seed = seed
    }
}

public enum SampleBuilder {
    /// Fixed timestamp `2026-01-01T00:00:00Z` for deterministic generated samples.
    public static let fixedDate = Date(timeIntervalSince1970: 1_767_225_600)

    public static let allDescriptors: [SampleDescriptor] = [
        .init(
            id: "first-plot", title: "First Plot", tag: "Basics",
            summary: "Seven data pairs in a table and a scatter figure with titled axes.", seed: 101),
        .init(
            id: "two-y-axes", title: "Two Y Axes", tag: "Axes",
            summary: "Two series plotted against independent bottom/left and top/right axes.", seed: 102),
        .init(
            id: "fit-error-bars", title: "Fit with Error Bars", tag: "Fitting",
            summary: "Scatter data with X and Y error bars and a live quadratic fit.", seed: 103),
        .init(
            id: "function-plots", title: "Function Plots", tag: "Functions",
            summary: "Cartesian, parametric, and polar function figures alongside a formula table.", seed: 104),
        .init(
            id: "exponential-decay", title: "Exponential Decay", tag: "Fitting",
            summary: "Noisy decay measurements fitted with a first-order exponential model.", seed: 105),
        .init(
            id: "multi-peak", title: "Multi-Peak Spectrum", tag: "Fitting",
            summary: "Two overlapping peaks fitted with a two-Gaussian model.", seed: 106),
        .init(
            id: "signal-processing", title: "Signal Processing", tag: "Signals",
            summary: "Raw signal compared with low-pass FFT filtering, Savitzky-Golay smoothing, and FFT spectrum.", seed: 107),
        .init(
            id: "statistics", title: "Statistics", tag: "Statistics",
            summary: "Three groups summarized with a box plot, a histogram, and column statistics.", seed: 108),
        .init(
            id: "matrix-contour", title: "Matrix and Contour", tag: "Matrix",
            summary: "Two-peak surface matrix shown as a heatmap and an eight-level contour plot.", seed: 109),
        .init(
            id: "time-series", title: "Time Series", tag: "Dates",
            summary: "Daily 2025 temperatures on a date axis with a 15-point moving average.", seed: 110),
        .init(
            id: "cooling-lab", title: "Cooling Lab", tag: "Lab",
            summary: "A guided lab from measured temperatures with units and missing readings to a fitted, reported cooling curve.",
            seed: 111),
    ]

    public static let tutorialVariantIDs: [String] = [
        "fit-error-bars-table",
        "signal-processing-table",
        "two-y-axes-table",
    ]

    public static func build(id: String) -> (state: ProjectState, workspace: WorkspaceState)? {
        let built: (ProjectState, WorkspaceState, UInt64)?
        switch id {
        case "first-plot": built = buildFirstPlot()
        case "two-y-axes": built = buildTwoYAxes(tableOnly: false)
        case "two-y-axes-table": built = buildTwoYAxes(tableOnly: true)
        case "fit-error-bars": built = buildFitErrorBars(tableOnly: false)
        case "fit-error-bars-table": built = buildFitErrorBars(tableOnly: true)
        case "function-plots": built = buildFunctionPlots()
        case "exponential-decay": built = buildExponentialDecay()
        case "multi-peak": built = buildMultiPeak()
        case "signal-processing": built = buildSignalProcessing(tableOnly: false)
        case "signal-processing-table": built = buildSignalProcessing(tableOnly: true)
        case "statistics": built = buildStatistics()
        case "matrix-contour": built = buildMatrixContour()
        case "time-series": built = buildTimeSeries()
        case "cooling-lab": built = buildCoolingLab()
        default: built = nil
        }
        guard let (builtState, builtWorkspace, seed) = built else { return nil }
        var state = builtState
        var workspace = builtWorkspace
        for tid in Array(state.tables.keys) {
            if var tbl = state.tables[tid] {
                for idx in tbl.columns.indices {
                    switch tbl.columns[idx].values {
                    case .number, .text:
                        tbl.columns[idx].format = .automatic(significant: 6)
                    case .date:
                        break
                    }
                }
                state.tables[tid] = tbl
            }
        }
        DerivationEngine.update(&state)
        let containsStudy = state.derivations.values.contains {
            if case .study = $0.spec { return true }
            return false
        }
        if !containsStudy {
            // The bundled 1.x fixtures keep their original package bytes.
            for id in state.derivations.keys {
                state.derivations[id]?.runRevision = 0
                state.derivations[id]?.provenance = nil
                state.derivations[id]?.result?.provenance = nil
            }
            for index in state.results.indices { state.results[index].result.provenance = nil }
        }
        canonicalize(&state, workspace: &workspace, seed: seed)
        return (state, workspace)
    }

    static func insertFigure(_ state: inout ProjectState, _ figure: Figure) -> UUID {
        let fid = (try? state.addFigure(name: figure.name)) ?? UUID()
        var copy = figure
        copy.id = fid
        state.figures[fid] = copy
        return fid
    }

    static func setSeriesColor(_ s: inout Series, _ color: RGBA) {
        s.style.line.color = color
        s.style.symbol.fill = color
        s.style.symbol.edge = color
    }

    /// Replaces every UUID in `state` and `workspace` with a deterministic UUID derived
    /// from `SplitMix64(seed:)`, and pins all timestamps to `fixedDate`.
    static func canonicalize(
        _ state: inout ProjectState, workspace: inout WorkspaceState, seed: UInt64
    ) {
        var rng = SplitMix64(seed: seed)
        var map: [UUID: UUID] = [:]

        func remap(_ old: UUID) -> UUID {
            if let existing = map[old] { return existing }
            let hi = rng.next()
            let lo = rng.next()
            let bytes: uuid_t = (
                UInt8((hi >> 56) & 0xFF), UInt8((hi >> 48) & 0xFF),
                UInt8((hi >> 40) & 0xFF), UInt8((hi >> 32) & 0xFF),
                UInt8((hi >> 24) & 0xFF), UInt8((hi >> 16) & 0xFF),
                UInt8(((hi >> 8) & 0x0F) | 0x40), UInt8(hi & 0xFF),
                UInt8(((lo >> 56) & 0x3F) | 0x80), UInt8((lo >> 48) & 0xFF),
                UInt8((lo >> 40) & 0xFF), UInt8((lo >> 32) & 0xFF),
                UInt8((lo >> 24) & 0xFF), UInt8((lo >> 16) & 0xFF),
                UInt8((lo >> 8) & 0xFF), UInt8(lo & 0xFF)
            )
            let fresh = UUID(uuid: bytes)
            map[old] = fresh
            return fresh
        }

        func remapOpt(_ old: UUID?) -> UUID? { old.map(remap) }

        func remapNode(_ node: NodeRef) -> NodeRef {
            switch node {
            case .folder(let id): return .folder(remap(id))
            case .table(let id): return .table(remap(id))
            case .matrix(let id): return .matrix(remap(id))
            case .figure(let id): return .figure(remap(id))
            case .note(let id): return .note(remap(id))
            case .notebook(let id): return .notebook(remap(id))
            }
        }

        // 1. Remap folders starting from rootFolder.
        let oldRoot = state.rootFolder
        state.rootFolder = remap(oldRoot)
        var newFolders: [UUID: Folder] = [:]
        for (_, oldFolder) in state.folders.sorted(by: { $0.value.name < $1.value.name }) {
            var f = oldFolder
            f.id = remap(f.id)
            f.children = f.children.map(remapNode)
            newFolders[f.id] = f
        }
        state.folders = newFolders

        // 2. Remap tables and their columns in name order.
        var newTables: [UUID: Table] = [:]
        for (_, oldTable) in state.tables.sorted(by: { $0.value.name < $1.value.name }) {
            var t = oldTable
            t.id = remap(t.id)
            t.columns = t.columns.map { col in
                var c = col
                c.id = remap(c.id)
                c.errorTarget = remapOpt(c.errorTarget)
                if case .derived(let did) = c.source {
                    c.source = .derived(remap(did))
                }
                return c
            }
            newTables[t.id] = t
        }
        state.tables = newTables

        // 3. Remap matrices.
        var newMatrices: [UUID: Matrix] = [:]
        for (_, oldMat) in state.matrices.sorted(by: { $0.value.name < $1.value.name }) {
            var m = oldMat
            m.id = remap(m.id)
            newMatrices[m.id] = m
        }
        state.matrices = newMatrices

        // 4. Remap notes.
        var newNotes: [UUID: Note] = [:]
        for (_, oldNote) in state.notes.sorted(by: { $0.value.name < $1.value.name }) {
            var n = oldNote
            n.id = remap(n.id)
            newNotes[n.id] = n
        }
        state.notes = newNotes

        // 5. Remap figures, layers, series, annotations.
        var newFigures: [UUID: Figure] = [:]
        for (_, oldFig) in state.figures.sorted(by: { $0.value.name < $1.value.name }) {
            var f = oldFig
            f.id = remap(f.id)
            f.layers = f.layers.map { layer in
                var l = layer
                l.id = remap(l.id)
                l.series = l.series.map { ser in
                    var s = ser
                    s.id = remap(s.id)
                    switch s.source {
                    case .columns(let tid, let x, let y, let xe, let ye, let extra):
                        s.source = .columns(
                            table: remap(tid), x: remapOpt(x), y: remap(y),
                            xError: remapOpt(xe), yError: remapOpt(ye),
                            extra: extra.map(remap))
                    case .matrix(let mid):
                        s.source = .matrix(remap(mid))
                    case .function:
                        break
                    }
                    return s
                }
                l.annotations = l.annotations.map { ann in
                    switch ann {
                    case .text(var t): t.id = remap(t.id); return .text(t)
                    case .line(var ln): ln.id = remap(ln.id); return .line(ln)
                    case .image(var im): im.id = remap(im.id); return .image(im)
                    }
                }
                return l
            }
            newFigures[f.id] = f
        }
        state.figures = newFigures

        // 6. Remap derivations.
        func remapRange(_ r: DataRange) -> DataRange {
            DataRange(
                table: remap(r.table), x: remapOpt(r.x), y: remap(r.y),
                yError: remapOpt(r.yError), rows: r.rows, xMin: r.xMin, xMax: r.xMax)
        }

        func remapSpec(_ spec: DerivationSpec) -> DerivationSpec {
            switch spec {
            case .columnFormula(var s):
                s.table = remap(s.table); s.column = remap(s.column); return .columnFormula(s)
            case .matrixFormula(var s):
                s.matrix = remap(s.matrix); return .matrixFormula(s)
            case .fit(var s):
                s.input = remapRange(s.input)
                if case .column(let cid) = s.weighting { s.weighting = .column(remap(cid)) }
                return .fit(s)
            case .statistics(var s):
                s.table = remap(s.table); s.columns = s.columns.map(remap); return .statistics(s)
            case .fft(var s):
                s.table = remap(s.table); s.real = remap(s.real); s.imaginary = remapOpt(s.imaginary)
                s.x = remapOpt(s.x)
                return .fft(s)
            case .fftFilter(var s): s.input = remapRange(s.input); return .fftFilter(s)
            case .smooth(var s): s.input = remapRange(s.input); return .smooth(s)
            case .interpolate(var s): s.input = remapRange(s.input); return .interpolate(s)
            case .integrate(var s): s.input = remapRange(s.input); return .integrate(s)
            case .differentiate(var s): s.input = remapRange(s.input); return .differentiate(s)
            case .correlate(var s):
                s.table = remap(s.table); s.x = remap(s.x); s.y = remapOpt(s.y)
                return .correlate(s)
            case .convolve(var s):
                s.table = remap(s.table); s.signal = remap(s.signal); s.response = remap(s.response)
                return .convolve(s)
            case .frequencyCount(var s):
                s.table = remap(s.table); s.column = remap(s.column)
                return .frequencyCount(s)
            case .study(var s):
                s.input.table = remap(s.input.table)
                for role in StudyRole.allCases {
                    s.input.roles[role] = remapOpt(s.input.roles[role])
                }
                return .study(s)
            }
        }

        func remapProvenance(_ original: ResultProvenance?) -> ResultProvenance? {
            guard var provenance = original else { return nil }
            provenance.derivation = remap(provenance.derivation)
            provenance.settings = remapSpec(provenance.settings)
            let inputs = provenance.inputs.sorted { $0.value.name < $1.value.name }
            provenance.inputs = [:]
            for (id, input) in inputs { provenance.inputs[remap(id)] = input }
            return provenance
        }

        var newDerivations: [UUID: Derivation] = [:]
        for (_, oldD) in state.derivations.sorted(by: { $0.value.name < $1.value.name }) {
            var d = oldD
            d.id = remap(d.id)
            d.spec = remapSpec(d.spec)
            d.output.table = remap(d.output.table)
            d.output.columns = d.output.columns.map(remap)
            d.output.matrix = remapOpt(d.output.matrix)
            var newRevs: [UUID: UInt64] = [:]
            for (k, v) in d.inputRevisions.sorted(by: {
                (d.inputNames[$0.key] ?? "") < (d.inputNames[$1.key] ?? "")
            }) {
                newRevs[remap(k)] = v
            }
            d.inputRevisions = newRevs
            var newNames: [UUID: String] = [:]
            for (k, v) in d.inputNames.sorted(by: { $0.value < $1.value }) {
                newNames[remap(k)] = v
            }
            d.inputNames = newNames
            d.provenance = remapProvenance(d.provenance)
            let resultProvenance = remapProvenance(d.result?.provenance)
            d.result?.provenance = resultProvenance
            d.result?.lastComputedAt = nil
            newDerivations[d.id] = d
        }
        state.derivations = newDerivations

        // 7. Remap results and pin createdAt.
        state.results = state.results.map { card in
            var c = card
            c.id = remap(c.id)
            c.derivation = remapOpt(c.derivation)
            c.result.provenance = remapProvenance(c.result.provenance)
            c.createdAt = fixedDate
            c.result.lastComputedAt = nil
            return c
        }

        // 8. Remap workspace item references.
        workspace.panes = workspace.panes.map { pane in
            WorkspaceState.Pane(
                tabs: pane.tabs.map { remapNode($0) },
                activeTab: pane.activeTab.map { remapNode($0) })
        }
    }

    static func splitWorkspace(noteID: UUID, figureID: UUID) -> WorkspaceState {
        var ws = WorkspaceState()
        ws.panes = [
            WorkspaceState.Pane(tabs: [.note(noteID)], activeTab: .note(noteID)),
            WorkspaceState.Pane(tabs: [.figure(figureID)], activeTab: .figure(figureID)),
        ]
        ws.focusedPane = 1
        ws.splitVisible = true
        ws.inspectorVisible = false
        return ws
    }

    static func singleTableWorkspace(tableID: UUID) -> WorkspaceState {
        var ws = WorkspaceState()
        ws.panes = [WorkspaceState.Pane(tabs: [.table(tableID)], activeTab: .table(tableID))]
        ws.focusedPane = 0
        ws.inspectorVisible = false
        return ws
    }

    static func addAboutNote(_ state: inout ProjectState, text: String) -> UUID {
        let id = (try? state.addNote(name: "About this sample")) ?? UUID()
        try? state.setNoteText(note: id, text: text)
        return id
    }
}
