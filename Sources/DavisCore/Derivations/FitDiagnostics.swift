public struct FitDiagnostics: Codable, Equatable {
    public var samples: Samples

    public init(samples: Samples) {
        self.samples = samples
    }

    public struct Samples: Codable, Equatable {
        public var sourceRows: [Int]
        public var x: [Double]
        public var observed: [Double]
        public var fitted: [Double]
        public var residuals: [Double]
        public var weights: [Double]

        public init(
            sourceRows: [Int], x: [Double], observed: [Double], fitted: [Double],
            residuals: [Double], weights: [Double]
        ) {
            self.sourceRows = sourceRows
            self.x = x
            self.observed = observed
            self.fitted = fitted
            self.residuals = residuals
            self.weights = weights
        }
    }
}
