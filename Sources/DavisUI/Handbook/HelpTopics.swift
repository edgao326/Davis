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
        // Davis 2.0 studies and teaching topics
        "study.summarize": ("learn-choosing", nil),
        "study.summarizeByGroup": ("learn-choosing", nil),
        "study.countValues": ("learn-choosing", nil),
        "study.checkRelationship": ("learn-relationships", nil),
        "study.compareWithValue": ("learn-uncertainty", "confidence-interval"),
        "study.compareTwoGroups": ("learn-choosing", "two-groups-or-paired"),
        "study.compareGroups": ("learn-uncertainty", "p-value"),
        "study.testAssociation": ("learn-relationships", "categories"),
        "study.choose": ("learn-choosing", nil),
        "study.preflight": ("learn-choosing", "when-a-method-does-not-fit-the-data"),
        "result.uncertainty": ("learn-uncertainty", nil),
        "result.pValue": ("learn-uncertainty", "p-value"),
        "result.exclusions": ("learn-missing-data", nil),
        "data.missing": ("learn-missing-data", nil),
        "fit.diagnostics": ("learn-fit-checks", nil),
        "fit.residuals": ("learn-fit-checks", "read-the-residuals"),
        "fit.weighting": ("learn-fit-checks", "weight-by-the-uncertainty"),
        "report.conclusion": ("learn-reporting", nil),
        "report.notebook": ("learn-reporting", "results-stay-linked"),
        "learn.lab": ("learn-lab", nil),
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
