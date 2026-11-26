import SwiftUI
import AppKit
import SpikeRender

/// Custom AppKit view that draws a grid of numbers with Core Graphics.
/// isFlipped = true so rows run top-to-bottom.
public final class GridView: NSView {
    public static let rows = 12
    public static let cols = 8

    public override var isFlipped: Bool { true }

    public override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) not supported") }

    public override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        ctx.setFillColor(NSColor.controlBackgroundColor.cgColor)
        ctx.fill(bounds)

        let cellW = bounds.width / CGFloat(Self.cols)
        let cellH = bounds.height / CGFloat(Self.rows)

        ctx.setStrokeColor(NSColor.separatorColor.cgColor)
        ctx.setLineWidth(0.5)
        for r in 0...Self.rows {
            ctx.stroke(CGRect(x: 0, y: CGFloat(r) * cellH, width: bounds.width, height: 0))
        }
        for c in 0...Self.cols {
            ctx.stroke(CGRect(x: CGFloat(c) * cellW, y: 0, width: 0, height: bounds.height))
        }

        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.monospacedDigitSystemFont(ofSize: 10, weight: .regular),
            .foregroundColor: NSColor.labelColor,
        ]
        for r in 0..<Self.rows {
            for c in 0..<Self.cols {
                let text = String(format: "%.3f", sin(Double(r * Self.cols + c)))
                let s = NSAttributedString(string: text, attributes: attrs)
                s.draw(at: CGPoint(x: CGFloat(c) * cellW + 4, y: CGFloat(r) * cellH + cellH / 2 - 6))
            }
        }
    }
}

/// Custom AppKit view that renders the SpikeRender figure (not flipped,
/// so it matches the PDF/bitmap coordinate convention).
public final class FigureView: NSView {
    public override init(frame frameRect: NSRect) {
        super.init(frame: frameRect)
        wantsLayer = true
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) not supported") }

    public override func draw(_ dirtyRect: NSRect) {
        guard let ctx = NSGraphicsContext.current?.cgContext else { return }
        ctx.saveGState()
        // Center the 400x300 figure in the view.
        let t = CGAffineTransform(
            translationX: (bounds.width - SpikeRender.figureSize.width) / 2,
            y: (bounds.height - SpikeRender.figureSize.height) / 2
        )
        ctx.concatenate(t)
        SpikeRender.drawFigure(in: ctx)
        ctx.restoreGState()
    }
}

struct GridRepresentable: NSViewRepresentable {
    func makeNSView(context: Context) -> GridView {
        GridView(frame: .zero)
    }

    func updateNSView(_ nsView: GridView, context: Context) {}
}

struct FigureRepresentable: NSViewRepresentable {
    func makeNSView(context: Context) -> FigureView {
        FigureView(frame: .zero)
    }

    func updateNSView(_ nsView: FigureView, context: Context) {}
}

/// Inspector contents, public so it can be hosted standalone for snapshots.
public struct SpikeInspector: View {
    @State private var name = "Gaussian fit"
    @State private var method = 0
    @State private var normalize = true

    public init() {}

    public var body: some View {
        Form {
            TextField("Name", text: $name)
            Picker("Method", selection: $method) {
                Text("Least squares").tag(0)
                Text("Robust").tag(1)
                Text("Bayesian").tag(2)
            }
            Toggle("Normalize", isOn: $normalize)
        }
        .padding()
    }
}

public struct RootView: View {
    @ObservedObject var document: SpikeDocument
    @State private var selection: Int? = 0
    @State private var inspectorShown = true

    public init(document: SpikeDocument) {
        self.document = document
    }

    public var body: some View {
        NavigationSplitView {
            List(0..<5, id: \.self, selection: $selection) { i in
                Label("Dataset \(i + 1)", systemImage: "chart.xyaxis.line")
            }
            .navigationTitle("Spike")
            .frame(minWidth: 180)
        } detail: {
            HSplitView {
                GridRepresentable()
                    .frame(minWidth: 300)
                FigureRepresentable()
                    .frame(minWidth: 300)
            }
            .inspector(isPresented: $inspectorShown) {
                SpikeInspector()
                    .inspectorColumnWidth(min: 220, ideal: 280, max: 320)
            }
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { } label: {
                        Label("Fit", systemImage: "chart.line.uptrend.xyaxis")
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button { } label: {
                        Label("Export", systemImage: "square.and.arrow.up")
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button { inspectorShown.toggle() } label: {
                        Label("Inspector", systemImage: "sidebar.trailing")
                    }
                }
            }
        }
    }
}
