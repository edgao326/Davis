import DavisCore
import DavisIO
import DavisPlot
import Foundation

func makeSamplesCommand(_ args: [String]) {
    guard let outIdx = args.firstIndex(of: "--out"), outIdx + 1 < args.count else {
        fail("usage: DavisTool make-samples --out <dir>")
    }
    let root = URL(fileURLWithPath: args[outIdx + 1])
    let samplesDir = root.appendingPathComponent("Samples", isDirectory: true)
    let dataDir = root.appendingPathComponent("SampleData", isDirectory: true)
    let fm = FileManager.default
    do {
        try fm.createDirectory(at: samplesDir, withIntermediateDirectories: true)
        try fm.createDirectory(at: dataDir, withIntermediateDirectories: true)
    } catch {
        fail("cannot create output directories: \(error)")
    }

    let allIDs = SampleBuilder.allDescriptors.map(\.id) + SampleBuilder.tutorialVariantIDs
    for id in allIDs {
        guard let built = SampleBuilder.build(id: id) else {
            fail("unknown sample \(id)")
        }
        let pkgURL = samplesDir.appendingPathComponent("\(id).davis", isDirectory: true)
        if fm.fileExists(atPath: pkgURL.path) {
            try? fm.removeItem(at: pkgURL)
        }
        do {
            try ProjectCodec.write(
                built.state, workspace: built.workspace, to: pkgURL,
                savedDate: SampleBuilder.fixedDate)
            // Render preview.png at 480 x 360 px (432 x 324 pt at 80 dpi) from the primary figure.
            if let primaryFig = primaryFigure(in: built.state, workspace: built.workspace) {
                let scene = SceneBuilder.build(primaryFig, data: built.state)
                let png = FigureExport.png(scene, dpi: 80)
                try png.write(to: pkgURL.appendingPathComponent("preview.png"))
            }
        } catch {
            fail("cannot write sample \(id): \(error)")
        }
        print("wrote \(pkgURL.path)")
    }

    for (name, data) in SampleBuilder.sampleDataFiles().sorted(by: { $0.key < $1.key }) {
        let url = dataDir.appendingPathComponent(name)
        do {
            try data.write(to: url)
        } catch {
            fail("cannot write \(name): \(error)")
        }
        print("wrote \(url.path)")
    }
}

private func primaryFigure(in state: ProjectState, workspace: WorkspaceState) -> Figure? {
    for pane in workspace.panes {
        if case .figure(let id) = pane.activeTab, let fig = state.figures[id] {
            return fig
        }
    }
    return state.figures.values.sorted(by: { $0.name < $1.name }).first
}
