import AppKit
import CoreGraphics
import DavisCore
import DavisPlot
import Foundation

/// Active figure canvas tool (UI §8.3).
public enum CanvasToolKind: String, CaseIterable, Identifiable {
    case pointer
    case zoom
    case pan
    case dataReader
    case range
    case text
    case line
    case arrow
    case peakPicker
    case translateVertical
    case translateHorizontal

    /// The 8 primary tools shown in the toolbar segmented control.
    public static var toolbarTools: [CanvasToolKind] {
        [.pointer, .zoom, .pan, .dataReader, .range, .text, .line, .arrow]
    }

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .pointer: return String(localized: "Select")
        case .zoom: return String(localized: "Zoom")
        case .pan: return String(localized: "Pan")
        case .dataReader: return String(localized: "Data Reader")
        case .range: return String(localized: "Range")
        case .text: return String(localized: "Text")
        case .line: return String(localized: "Line")
        case .arrow: return String(localized: "Arrow")
        case .peakPicker: return String(localized: "Pick Centres")
        case .translateVertical: return String(localized: "Translate Vertical")
        case .translateHorizontal: return String(localized: "Translate Horizontal")
        }
    }

    public var symbol: String {
        switch self {
        case .pointer: return "cursorarrow"
        case .zoom: return "plus.magnifyingglass"
        case .pan: return "hand.raised"
        case .dataReader: return "scope"
        case .range: return "arrow.left.and.right"
        case .text: return "textformat"
        case .line: return "line.diagonal"
        case .arrow: return "arrow.up.right"
        case .peakPicker: return "target"
        case .translateVertical: return "arrow.up.and.down"
        case .translateHorizontal: return "arrow.left.and.right"
        }
    }
}

/// Inspector scope matching the current figure selection (UI §8.4).
public enum FigureInspectorScope: String, CaseIterable, Identifiable {
    case figure = "Figure"
    case axes = "Axes"
    case series = "Series"
    case text = "Text"

    public var id: String { rawValue }
}

/// Selected X data range stored per figure for analyses (UI §8.3).
public struct FigureDataRange: Equatable {
    public var layerID: UUID
    public var minX: Double
    public var maxX: Double

    public init(layerID: UUID, minX: Double, maxX: Double) {
        self.layerID = layerID
        self.minX = min(minX, maxX)
        self.maxX = max(minX, maxX)
    }
}

/// Synthetic or real mouse event in figure page coordinates (points, bottom-left origin).
public struct CanvasEvent: Equatable {
    public var point: CGPoint
    public var shift: Bool
    public var option: Bool
    public var command: Bool
    public var clickCount: Int

    public init(
        point: CGPoint, shift: Bool = false, option: Bool = false,
        command: Bool = false, clickCount: Int = 1
    ) {
        self.point = point
        self.shift = shift
        self.option = option
        self.command = command
        self.clickCount = clickCount
    }
}

public enum CanvasKey: Equatable {
    case leftArrow
    case rightArrow
    case upArrow
    case downArrow
    case delete
    case escape
    case enter
}

/// Protocol shared by every figure canvas tool (part-3 M5).
public protocol CanvasTool: AnyObject {
    var hint: String { get }
    var cursor: NSCursor { get }
    func mouseDown(_ e: CanvasEvent)
    func mouseDragged(_ e: CanvasEvent)
    func mouseUp(_ e: CanvasEvent)
    func mouseMoved(_ e: CanvasEvent)
    func keyDown(_ key: CanvasKey) -> Bool
    func overlay() -> [SceneItem]
}

/// A breadcrumb entry in the figure editor's top bar.
public struct BreadcrumbSegment: Identifiable, Equatable {
    public let id: String
    public let title: String
    public let element: ElementRef

    public init(id: String, title: String, element: ElementRef) {
        self.id = id
        self.title = title
        self.element = element
    }
}

/// Selection state for one figure canvas (UI §8.2).
@Observable
public final class CanvasSelection {
    public var element: ElementRef = .figure

    public init(element: ElementRef = .figure) {
        self.element = element
    }

    public func select(_ ref: ElementRef) {
        element = ref
    }

    public var scope: FigureInspectorScope {
        switch element {
        case .figure, .layer: return .figure
        case .axis, .tickLabels, .grid: return .axes
        case .series, .point, .colorBar: return .series
        case .layerTitle, .axisTitle, .legend, .annotation: return .text
        }
    }

    public var layerID: UUID? {
        switch element {
        case .figure: return nil
        case .layer(let l), .layerTitle(let l),
            .axis(let l, _), .axisTitle(let l, _), .tickLabels(let l, _), .grid(let l, _),
            .series(let l, _), .point(let l, _, _),
            .legend(let l), .annotation(let l, _), .colorBar(let l, _):
            return l
        }
    }

    public func breadcrumbs(in figure: Figure) -> [BreadcrumbSegment] {
        var out = [BreadcrumbSegment(id: "fig", title: String(localized: "Figure"), element: .figure)]
        guard let lid = layerID, let layerIdx = figure.layers.firstIndex(where: { $0.id == lid }) else {
            return out
        }
        let layer = figure.layers[layerIdx]
        out.append(
            BreadcrumbSegment(
                id: "layer-\(lid)", title: String(localized: "Layer \(layerIdx + 1)"),
                element: .layer(lid)))

        switch element {
        case .figure, .layer:
            break
        case .layerTitle:
            out.append(BreadcrumbSegment(id: "ltitle", title: String(localized: "Title"), element: element))
        case .axis(_, let pos):
            out.append(BreadcrumbSegment(id: "ax-\(pos.rawValue)", title: axisName(pos), element: element))
        case .axisTitle(_, let pos):
            out.append(BreadcrumbSegment(id: "ax-\(pos.rawValue)", title: axisName(pos), element: .axis(layer: lid, position: pos)))
            out.append(BreadcrumbSegment(id: "axtitle-\(pos.rawValue)", title: String(localized: "Title"), element: element))
        case .tickLabels(_, let pos):
            out.append(BreadcrumbSegment(id: "ax-\(pos.rawValue)", title: axisName(pos), element: .axis(layer: lid, position: pos)))
            out.append(BreadcrumbSegment(id: "ticks-\(pos.rawValue)", title: String(localized: "Ticks"), element: element))
        case .grid(_, let pos):
            out.append(BreadcrumbSegment(id: "grid-\(pos.rawValue)", title: String(localized: "Grid"), element: element))
        case .series(_, let sid):
            let name = layer.series.first(where: { $0.id == sid })?.label ?? String(localized: "Series")
            out.append(BreadcrumbSegment(id: "s-\(sid)", title: String(localized: "Series \"\(name)\""), element: element))
        case .point(_, let sid, let row):
            let name = layer.series.first(where: { $0.id == sid })?.label ?? String(localized: "Series")
            out.append(BreadcrumbSegment(id: "s-\(sid)", title: String(localized: "Series \"\(name)\""), element: .series(layer: lid, id: sid)))
            out.append(BreadcrumbSegment(id: "pt-\(row)", title: String(localized: "Row \(row + 1)"), element: element))
        case .legend:
            out.append(BreadcrumbSegment(id: "leg", title: String(localized: "Legend"), element: element))
        case .annotation(_, let aid):
            out.append(BreadcrumbSegment(id: "ann-\(aid)", title: String(localized: "Annotation"), element: element))
        case .colorBar(_, let sid):
            out.append(BreadcrumbSegment(id: "cb-\(sid)", title: String(localized: "Colour Bar"), element: element))
        }
        return out
    }

    private func axisName(_ pos: AxisPosition) -> String {
        switch pos {
        case .bottom: return String(localized: "Bottom Axis")
        case .left: return String(localized: "Left Axis")
        case .top: return String(localized: "Top Axis")
        case .right: return String(localized: "Right Axis")
        }
    }
}

/// Bridge between tools and the figure canvas / project state (pure & mockable for tests).
public protocol CanvasToolContext: AnyObject {
    var figureID: UUID { get }
    var figure: Figure? { get }
    var projectState: ProjectState { get }
    var scene: Scene { get }
    var selection: CanvasSelection { get }
    var dataRange: FigureDataRange? { get set }

    func performEdit(_ title: String, coalesceKey: String?, _ body: (inout ProjectState) throws -> Void)
    func beginTextEdit(for element: ElementRef)
    func setStatusHint(_ text: String)
    func invalidateOverlay()
}

extension ProjectState {
    mutating func updateAxis(
        figure id: UUID, layer layerID: UUID, edge: AxisPosition, _ update: (inout Axis) -> Void
    ) throws {
        switch edge {
        case .bottom: try updateAxis(figure: id, layer: layerID, position: HorizontalAxis.bottom, update)
        case .top: try updateAxis(figure: id, layer: layerID, position: HorizontalAxis.top, update)
        case .left: try updateAxis(figure: id, layer: layerID, position: VerticalAxis.left, update)
        case .right: try updateAxis(figure: id, layer: layerID, position: VerticalAxis.right, update)
        }
    }
}
