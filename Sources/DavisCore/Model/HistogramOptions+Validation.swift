extension HistogramOptions {
    public static let maximumBinCount = 10_000

    public var hasValidManualRange: Bool {
        let count = (end - begin) / binSize
        return begin.isFinite && end.isFinite && binSize.isFinite && binSize > 0
            && count > 0 && count <= Double(Self.maximumBinCount)
    }
}
