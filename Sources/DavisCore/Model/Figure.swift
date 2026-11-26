import Foundation

public struct RGBA: Codable, Equatable { public var red: Double; public var green: Double; public var blue: Double; public var alpha = 1.0
    public init(_ r: Double, _ g: Double, _ b: Double, _ a: Double = 1) { red=r; green=g; blue=b; alpha=a }
    public static let white = RGBA(1,1,1), black = RGBA(0,0,0)
}
public struct UnitRect: Codable, Equatable { public var x=0.0,y=0.0,width=1.0,height=1.0 }
public enum FrameStyle: String, Codable, Equatable { case open, boxed }
public enum AxisScale: String, Codable, Equatable { case linear, log10 }
public enum TickDirection: String, Codable, Equatable { case out, `in`, both, none }
public enum AxisLabelFormat: Codable, Equatable { case automatic, decimal(Int), scientific(Int), date(String), month, weekday, text(table: UUID, column: UUID) }
public enum HorizontalAxis: String, Codable, Equatable { case bottom, top }
public enum VerticalAxis: String, Codable, Equatable { case left, right }
public enum DashStyle: String, Codable, Equatable { case solid, dashed, dotted, dashDot }
public enum SymbolShape: String, Codable, Equatable { case none, circle, square, diamond, triangle, cross, plus }
public enum VectorAnchor: String, Codable, Equatable { case tail, middle, head }

public struct LineStyle: Codable, Equatable { public var visible=true; public var color=RGBA.black; public var width=1.0; public var dash=DashStyle.solid }
public struct SymbolStyle: Codable, Equatable { public var visible=true; public var shape=SymbolShape.circle; public var size=5.0; public var fill=RGBA.black; public var edge=RGBA.black; public var edgeWidth=1.0 }
public struct FillStyle: Codable, Equatable { public var visible=false; public var color=RGBA.black; public var opacity=0.3 }
public struct ErrorBarStyle: Codable, Equatable { public var color: RGBA?; public var width=1.0; public var cap=4.0; public var plus=true; public var minus=true }
public struct BarStyle: Codable, Equatable { public var gapPercent=20.0; public var offsetPercent=0.0 }
public struct HistogramOptions: Codable, Equatable { public var automatic=true; public var binSize=1.0; public var begin=0.0; public var end=1.0 }
public struct BoxOptions: Codable, Equatable { public var boxRangeLow=25.0,boxRangeHigh=75.0,whiskerRangeLow=5.0,whiskerRangeHigh=95.0,boxWidth=0.5 }
public struct ColorMapStyle: Codable, Equatable { public var name="viridis"; public var min: Double?; public var max: Double? }
public struct ContourOptions: Codable, Equatable { public var levels=8; public var lineColor: RGBA? }
public struct VectorOptions: Codable, Equatable { public var headLength=8.0; public var headAngle=25.0; public var filled=true; public var anchor=VectorAnchor.tail }
public struct SeriesStyle: Codable, Equatable {
    public var line=LineStyle(); public var symbol=SymbolStyle(); public var fill=FillStyle(); public var errorBars=ErrorBarStyle()
    public var bars=BarStyle(); public var histogram=HistogramOptions(); public var box=BoxOptions(); public var colorMap=ColorMapStyle()
    public var contour=ContourOptions(); public var vector=VectorOptions()
}

public enum SeriesKind: String, Codable, Equatable {
    case line, scatter, lineSymbol, dropLines, spline, stepsVertical, stepsHorizontal, columns, bars, area, pie
    case vectorsXYXY, vectorsXYAM, histogram, box, heatmap, contour, contourFilled, grayscale
}
public enum FunctionSource: Codable, Equatable { case cartesian(expression: String, from: Double, to: Double, points: Int), parametric(x: String, y: String, from: Double, to: Double, points: Int), polar(r: String, theta: String, from: Double, to: Double, points: Int) }
public enum SeriesSource: Codable, Equatable { case columns(table: UUID, x: UUID?, y: UUID, xError: UUID?, yError: UUID?, extra: [UUID]), function(FunctionSource), matrix(UUID) }
public struct Series: Codable, Equatable {
    public var id: UUID; public var label: String; public var kind: SeriesKind; public var source: SeriesSource
    public var xAxis=HorizontalAxis.bottom; public var yAxis=VerticalAxis.left; public var visible=true; public var rows: Range<Int>?; public var style=SeriesStyle()
    public init(id: UUID, label: String, kind: SeriesKind, source: SeriesSource) { self.id=id; self.label=label; self.kind=kind; self.source=source }
}
public enum LegendPosition: Codable, Equatable { case topLeft, topRight, bottomLeft, bottomRight, custom(x: Double, y: Double) }
public struct Legend: Codable, Equatable { public var visible=true; public var position=LegendPosition.topRight; public var columns=1; public var framed=false }
public struct TextAnnotation: Codable, Equatable { public var id=UUID(); public var text: String=""; public var x=0.0,y=0.0; public var pageCoordinates=false }
public struct LineAnnotation: Codable, Equatable { public var id=UUID(); public var x1=0.0,y1=0.0,x2=0.0,y2=0.0; public var arrowHead=false; public var pageCoordinates=false }
public struct ImageAnnotation: Codable, Equatable { public var id=UUID(); public var data=Data(); public var x=0.0,y=0.0,width=1.0,height=1.0; public var pageCoordinates=false }
public enum Annotation: Codable, Equatable { case text(TextAnnotation), line(LineAnnotation), image(ImageAnnotation)
    public var id: UUID { switch self { case .text(let a): return a.id; case .line(let a): return a.id; case .image(let a): return a.id } }
}
public struct Axis: Codable, Equatable {
    public var visible=true; public var title=""; public var scale=AxisScale.linear; public var autoRange=true
    public var min=0.0,max=1.0,inverted=false; public var majorStep: Double?; public var minorCount: Int?
    public var tickDirection=TickDirection.out; public var labelsVisible=true; public var labelFormat=AxisLabelFormat.automatic
    public var labelRotation=0.0; public var color=RGBA.black; public var lineWidth=1.0; public var majorGrid: LineStyle?; public var minorGrid: LineStyle?
}
public struct Layer: Codable, Equatable {
    public var id: UUID; public var frame=UnitRect(); public var title=""; public var frameStyle=FrameStyle.open; public var plotFill: RGBA?
    public var bottom=Axis(),left=Axis(),top=Axis(),right=Axis(); public var series: [Series]=[]; public var legend=Legend(); public var annotations: [Annotation]=[]
    public init(id: UUID) { self.id=id }
}
public struct Figure: Codable, Equatable {
    public var id: UUID; public var name: String; public var label=""; public var width=640.0,height=480.0,baseFontSize=10.0
    public var fontFamily="Helvetica Neue"; public var background=RGBA.white; public var layers: [Layer]; public var alignPlotAreas=true; public var revision: UInt64=0
    public init(id: UUID, name: String) { self.id=id; self.name=name; layers=[Layer(id: UUID())] }
}
