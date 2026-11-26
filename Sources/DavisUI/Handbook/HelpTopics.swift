import Foundation

/// Maps inspector / analysis `helpTopic` identifiers to Handbook pages and optional heading anchors.
public enum HelpTopics {
    public static let mapping: [String: (pageID: String, anchor: String?)] = [
        // Table & Matrix inspector
        "table.column": ("tables-columns", nil),
        "table.formula": ("tables-formulas", nil),
        "table.dimensions": ("tables-entering", nil),
        "table.statistics": ("tables-statistics", nil),
        "matrix.dimensions": ("matrices-working", nil),
        "matrix.coordinates": ("matrices-working", nil),
        "matrix.formula": ("matrices-working", nil),
        "matrix.display": ("matrices-plots", nil),
        // Figure inspector
        "figure.page": ("figures-themes", nil),
        "figure.layers": ("figures-layers", nil),
        "figure.axes": ("figures-axes", nil),
        "figure.series": ("figures-styling", nil),
        "figure.text": ("figures-annotations", nil),
        "figure.export": ("figures-export", nil),
        // Analysis forms
        "analysis.fit": ("analysis-fit-builtin", nil),
        "analysis.customFit": ("analysis-fit-custom", nil),
        "analysis.multiPeak": ("analysis-multipeak", nil),
        "analysis.fft": ("analysis-fft", nil),
        "analysis.fftFilter": ("analysis-fft-filter", nil),
        "analysis.smooth": ("analysis-smoothing", nil),
        "analysis.interpolate": ("analysis-interpolation", nil),
        "analysis.integrate": ("analysis-calculus", nil),
        "analysis.differentiate": ("analysis-calculus", nil),
        "analysis.correlate": ("analysis-correlation", nil),
        "analysis.convolve": ("analysis-correlation", nil),
        "analysis.statistics": ("tables-statistics", nil),
        // General / Settings / Python
        "import": ("tables-importing", nil),
        "python.setup": ("python-setup", nil),
        "scidavis.migration": ("more-from-scidavis", nil),
        "reference.functions": ("reference-functions", nil),
        "reference.shortcuts": ("reference-shortcuts", nil),
    ]

    public static func resolve(_ topic: String) -> (pageID: String, anchor: String?)? {
        if let mapped = mapping[topic] { return mapped }
        if HandbookIndex.shared.page(id: topic) != nil { return (topic, nil) }
        return nil
    }
}
