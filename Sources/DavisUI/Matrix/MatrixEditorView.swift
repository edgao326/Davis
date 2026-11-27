import AppKit
import DavisCore
import DavisPlot
import SwiftUI

/// Display mode of the matrix editor (UI §10).
public enum MatrixDisplayMode: String, CaseIterable {
    case data = "Data"
    case image = "Image"
}

/// Sheets presented by the matrix editor.
public enum MatrixSheet: String, Identifiable, Equatable {
    case dimensions
    case coordinates
    public var id: String { rawValue }
}

/// The matrix editor: compact-header grid + Data | Image switch wired to the workspace (UI §10).
public struct MatrixEditorView: View {
    let matrixID: UUID
    @Bindable var workspace: WorkspaceModel
    let project: ProjectModel

    @State private var adapter: MatrixGridAdapter
    @State private var sheet: MatrixSheet?
    @State private var mode: MatrixDisplayMode = .data
    @State private var colorMapName: String = "viridis"

    public init(matrixID: UUID, workspace: WorkspaceModel, project: ProjectModel) {
        self.matrixID = matrixID
        self.workspace = workspace
        self.project = project
        _adapter = State(
            initialValue: MatrixGridAdapter(
                matrixID: matrixID, project: project, workspace: workspace))
    }

    public var body: some View {
        let _ = project.revision
        VStack(spacing: 0) {
            HStack(spacing: DS.Space.m) {
                Picker(String(localized: "Matrix display"), selection: $mode) {
                    ForEach(MatrixDisplayMode.allCases, id: \.self) { m in
                        Text(m.rawValue).tag(m)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .controlSize(.small)
                .frame(width: DS.Size.compactPicker)

                if mode == .image {
                    Picker("Colour map", selection: $colorMapName) {
                        ForEach(ColorMaps.allNames, id: \.self) { name in
                            Text(name).tag(name)
                        }
                    }
                    .controlSize(.small)
                    .frame(width: DS.Size.mediumPicker)
                }
                Spacer()
            }
            .padding(.horizontal, DS.Space.m)
            .padding(.vertical, DS.Space.s)
            .background(DS.windowBackground)

            Divider()

            if mode == .data {
                GridEditorView(adapter: adapter, revision: project.revision) { grid in
                    adapter.grid = grid
                    installActions()
                }
            } else {
                matrixImageView
            }
        }
        .onAppear { installActions() }
        .onDisappear { uninstallActions() }
        .onChange(of: workspace.matrixSheet) {
            if let requested = workspace.matrixSheet {
                sheet = requested
                workspace.matrixSheet = nil
            }
        }
        .sheet(item: $sheet) { request in
            MatrixSheets(request: request, matrixID: matrixID, project: project)
        }
        .background(DS.textBackground)
    }

    @ViewBuilder
    private var matrixImageView: some View {
        if let matrix = project.state.matrices[matrixID],
            let built = ColorMaps.image(for: matrix, mapName: colorMapName)
        {
            GeometryReader { _ in
                ZStack {
                    DS.canvasBackdrop
                    Image(decorative: built.image, scale: 1.0, orientation: .up)
                        .interpolation(.none)
                        .resizable()
                        .aspectRatio(
                            CGFloat(max(1, matrix.columns)) / CGFloat(max(1, matrix.rows)),
                            contentMode: .fit)
                        .padding(DS.Space.l)
                }
            }
        } else {
            Text("Empty matrix")
                .font(DS.Fonts.body)
                .foregroundStyle(DS.secondaryLabel)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private func installActions() {
        var actions = TableActions()
        let adapter = self.adapter
        actions.copy = { cut in
            guard let grid = adapter.grid else { return }
            let text = adapter.copyText(of: grid.selection)
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(text, forType: .string)
            if cut { adapter.gridDeleteSelection(grid) }
        }
        actions.paste = { transposed in
            guard let grid = adapter.grid,
                let text = NSPasteboard.general.string(forType: .string),
                let cell = grid.selection.activeCell
            else { return }
            var rows = GridClipboard.parse(text)
            if transposed {
                let columns = rows.map(\.count).max() ?? 0
                rows = (0..<columns).map { c in rows.map { $0[safe: c] ?? "" } }
            }
            adapter.grid(grid, paste: rows, at: cell)
        }
        actions.selectAll = { adapter.grid?.selectAll() }
        actions.beginEdit = {
            guard let grid = adapter.grid,
                let cell = grid.selection.activeCell
            else { return }
            grid.beginEdit(at: cell)
        }
        workspace.tableActions = actions
    }

    private func uninstallActions() {
        if workspace.activeItem != .matrix(matrixID) { return }
        workspace.tableActions = nil
        workspace.selectionStats = nil
    }
}
