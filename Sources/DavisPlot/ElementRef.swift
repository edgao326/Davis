import Foundation

/// Which edge of a layer an axis occupies.
public enum AxisPosition: String, Codable, Equatable, Hashable {
    case bottom, left, top, right
}

/// Identifies the model element that produced a `SceneItem` (architecture §11).
public enum ElementRef: Equatable, Hashable {
    case figure
    case layer(UUID)
    case layerTitle(UUID)
    case axis(layer: UUID, position: AxisPosition)
    case axisTitle(layer: UUID, position: AxisPosition)
    case tickLabels(layer: UUID, position: AxisPosition)
    case grid(layer: UUID, position: AxisPosition)
    case series(layer: UUID, id: UUID)
    case point(layer: UUID, series: UUID, row: Int)
    case legend(layer: UUID)
    case annotation(layer: UUID, id: UUID)
    case colorBar(layer: UUID, series: UUID)
}
