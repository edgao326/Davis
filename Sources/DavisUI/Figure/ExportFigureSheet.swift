import AppKit
import DavisCore
import DavisPlot
import SwiftUI
import UniformTypeIdentifiers

public enum ExportFigureFormat: String, CaseIterable, Identifiable {
    case pdf = "PDF"
    case svg = "SVG"
    case png = "PNG"

    public var id: String { rawValue }

    public var utType: UTType {
        switch self {
        case .pdf: return .pdf
        case .svg: return .svg
        case .png: return .png
        }
    }

    public var fileExtension: String { rawValue.lowercased() }
}

/// Export Figure sheet (UI design §13): PDF, SVG, or PNG with DPI and background options.
public struct ExportFigureSheet: View {
    let figure: Figure
    let onCancel: () -> Void
    let onExport: (ExportFigureFormat, Double, Bool) -> Void

    @State private var format: ExportFigureFormat = .pdf
    @State private var dpi: Double = 300
    @State private var transparentBackground = false

    public init(
        figure: Figure,
        onCancel: @escaping () -> Void,
        onExport: @escaping (ExportFigureFormat, Double, Bool) -> Void
    ) {
        self.figure = figure
        self.onCancel = onCancel
        self.onExport = onExport
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: DS.Space.l) {
            Text(String(localized: "Export Figure"))
                .font(DS.Fonts.section)

            VStack(alignment: .leading, spacing: DS.Space.m) {
                HStack(spacing: DS.Space.m) {
                    Text(String(localized: "Format"))
                        .font(DS.Fonts.control)
                        .foregroundStyle(DS.secondaryLabel)
                        .frame(width: DS.Size.inspectorLabel, alignment: .trailing)
                    Picker("", selection: $format) {
                        ForEach(ExportFigureFormat.allCases) { fmt in
                            Text(fmt.rawValue).tag(fmt)
                        }
                    }
                    .pickerStyle(.segmented)
                    .labelsHidden()
                    .controlSize(.small)
                }

                if format == .png {
                    HStack(spacing: DS.Space.m) {
                        Text(String(localized: "Resolution"))
                            .font(DS.Fonts.control)
                            .foregroundStyle(DS.secondaryLabel)
                            .frame(width: DS.Size.inspectorLabel, alignment: .trailing)
                        Picker("", selection: $dpi) {
                            Text("72 dpi").tag(72.0)
                            Text("150 dpi").tag(150.0)
                            Text("300 dpi").tag(300.0)
                            Text("600 dpi").tag(600.0)
                        }
                        .labelsHidden()
                        .controlSize(.small)
                    }

                    HStack(spacing: DS.Space.m) {
                        Spacer().frame(width: DS.Size.inspectorLabel)
                        Toggle(String(localized: "Transparent background"), isOn: $transparentBackground)
                            .controlSize(.small)
                    }
                }

                HStack(spacing: DS.Space.m) {
                    Text(String(localized: "Size"))
                        .font(DS.Fonts.control)
                        .foregroundStyle(DS.secondaryLabel)
                        .frame(width: DS.Size.inspectorLabel, alignment: .trailing)
                    Text(sizeSummary)
                        .font(DS.Fonts.status)
                        .foregroundStyle(DS.secondaryLabel)
                }
            }

            Divider()

            HStack {
                Spacer()
                Button(String(localized: "Cancel"), role: .cancel, action: onCancel)
                    .keyboardShortcut(.cancelAction)
                Button(String(localized: "Export…")) {
                    onExport(format, dpi, transparentBackground)
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(DS.Space.xl)
        .frame(width: 380)
    }

    private var sizeSummary: String {
        guard let w = Int(exactly: round(figure.width)), let h = Int(exactly: round(figure.height)) else {
            return String(localized: "Invalid dimensions")
        }
        if format == .png {
            guard let pxW = Int(exactly: round(figure.width * dpi / 72.0)),
                let pxH = Int(exactly: round(figure.height * dpi / 72.0))
            else { return String(localized: "Invalid dimensions") }
            return "\(w) × \(h) pt (\(pxW) × \(pxH) px)"
        }
        return "\(w) × \(h) pt"
    }
}

public enum FigureExportActions {
    public static func exportData(
        figure: Figure, state: ProjectState, format: ExportFigureFormat,
        dpi: Double = 300, transparent: Bool = false
    ) -> Data? {
        var fig = figure
        if transparent && format == .png {
            fig.background = RGBA(1, 1, 1, 0)
        }
        let scene = SceneBuilder.build(fig, data: state)
        switch format {
        case .pdf: return FigureExport.pdf(scene)
        case .svg: return Data(FigureExport.svg(scene).utf8)
        case .png:
            let data = FigureExport.png(scene, dpi: dpi)
            return data.isEmpty ? nil : data
        }
    }

    public static func presentExportSheet(
        figure: Figure, state: ProjectState, window: NSWindow?
    ) {
        let sheetWindow = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 380, height: 240),
            styleMask: [.titled], backing: .buffered, defer: false)
        let closeSheet = {
            if let parent = window {
                parent.endSheet(sheetWindow)
            } else {
                sheetWindow.close()
            }
        }
        let view = ExportFigureSheet(
            figure: figure,
            onCancel: closeSheet,
            onExport: { format, dpi, transparent in
                closeSheet()
                let panel = NSSavePanel()
                panel.allowedContentTypes = [format.utType]
                panel.nameFieldStringValue = "\(figure.name).\(format.fileExtension)"
                guard panel.runModal() == .OK, let url = panel.url else { return }
                if let data = exportData(
                    figure: figure, state: state, format: format,
                    dpi: dpi, transparent: transparent)
                {
                    try? data.write(to: url)
                }
            })
        sheetWindow.contentView = NSHostingView(rootView: view)
        if let parent = window {
            parent.beginSheet(sheetWindow)
        } else {
            sheetWindow.center()
            sheetWindow.makeKeyAndOrderFront(nil)
        }
    }

    public static func exportAllFigures(state: ProjectState, format: ExportFigureFormat = .pdf) {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.prompt = String(localized: "Export Here")
        guard panel.runModal() == .OK, let folder = panel.url else { return }
        for fig in state.figures.values.sorted(by: { $0.name < $1.name }) {
            guard let data = exportData(figure: fig, state: state, format: format) else { continue }
            let url = folder.appendingPathComponent("\(fig.name).\(format.fileExtension)")
            try? data.write(to: url)
        }
    }

    public static func copyFigureToPasteboard(figure: Figure, state: ProjectState) {
        let scene = SceneBuilder.build(figure, data: state)
        let pb = NSPasteboard.general
        pb.clearContents()
        let item = NSPasteboardItem()
        let pdf = FigureExport.pdf(scene)
        if !pdf.isEmpty {
            item.setData(pdf, forType: .pdf)
        }
        let png = FigureExport.png(scene, dpi: 300)
        if !png.isEmpty {
            item.setData(png, forType: .png)
        }
        pb.writeObjects([item])
    }

    public static func printFigure(figure: Figure, state: ProjectState, window: NSWindow?) {
        let scene = SceneBuilder.build(figure, data: state)
        let printInfo = NSPrintInfo.shared.copy() as? NSPrintInfo ?? NSPrintInfo()
        let printable = printInfo.imageablePageBounds.size
        let scale = min(
            1.0,
            printable.width / max(1, scene.size.width),
            printable.height / max(1, scene.size.height))
        let viewSize = CGSize(width: scene.size.width * scale, height: scene.size.height * scale)
        let view = FigurePrintView(scene: scene, frame: CGRect(origin: .zero, size: viewSize), scale: scale)
        let op = NSPrintOperation(view: view, printInfo: printInfo)
        op.showsPrintPanel = true
        op.showsProgressPanel = true
        if let window {
            op.runModal(for: window, delegate: nil, didRun: nil, contextInfo: nil)
        } else {
            op.run()
        }
    }
}

private final class FigurePrintView: NSView {
    private let scene: DavisPlot.Scene
    private let scale: CGFloat

    init(scene: DavisPlot.Scene, frame: CGRect, scale: CGFloat) {
        self.scene = scene
        self.scale = scale
        super.init(frame: frame)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError() }

    override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        ctx.saveGState()
        ctx.scaleBy(x: scale, y: scale)
        CGSceneRenderer.draw(scene, in: ctx)
        ctx.restoreGState()
    }
}
