import DavisCore
import Foundation

struct ProjectedPoint3D: Equatable {
    var x: Double
    var y: Double
    var depth: Double
}

struct Projection3D {
    private let sinAz: Double
    private let cosAz: Double
    private let sinEl: Double
    private let cosEl: Double
    private let zoom: Double

    init(_ camera: Plot3DCamera) {
        let azimuth = (camera.azimuth.isFinite ? camera.azimuth : 0) * (.pi / 180)
        let elevation = (camera.elevation.isFinite ? camera.elevation : 0) * (.pi / 180)
        sinAz = sin(azimuth)
        cosAz = cos(azimuth)
        sinEl = sin(elevation)
        cosEl = cos(elevation)
        zoom = camera.zoom.isFinite ? min(3, max(0.4, camera.zoom)) : 1
    }

    func project(_ point: PlotPoint3D) -> ProjectedPoint3D {
        let x = point.x * cosAz - point.y * sinAz
        let y = point.x * sinAz + point.y * cosAz
        return ProjectedPoint3D(
            x: x * zoom,
            y: (point.z * cosEl - y * sinEl) * zoom,
            depth: y * cosEl + point.z * sinEl)
    }
}

struct PlotDomain3D {
    var low: Double
    var high: Double

    func fraction(_ value: Double) -> Double {
        let span = high - low
        guard span > 0 else { return 0.5 }
        if span.isFinite { return (value - low) / span }
        return (value / 2 - low / 2) / (high / 2 - low / 2)
    }

    func value(at fraction: Double) -> Double { (1 - fraction) * low + fraction * high }
}
