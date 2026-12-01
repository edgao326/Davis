import DavisNumerics

struct StatisticsStudyRunner: StudyRunner {
    let methods = StatisticsStudyMethod.allCases.map(\.descriptor)

    func run(_ data: StudyData, method id: StudyMethodID, settings: [String: StudySetting]) throws -> StudyResult {
        guard let method = StatisticsStudyMethod(rawValue: id.rawValue) else {
            throw EditError("Choose an available statistics method.")
        }
        do {
            return try evaluate(data, method: method, settings: settings)
        } catch let error as InferenceError {
            switch error {
            case .insufficientData:
                let message: String
                switch method {
                case .groupedSummary: message = "Include at least one complete measurement and group label."
                case .oneSampleT: message = "Include at least two measurements."
                case .pairedT: message = "Include at least two complete pairs."
                case .welchT: message = "Include at least two measurements per group."
                case .oneWayANOVA: message = "Include at least two groups and more complete rows than groups."
                case .chiSquare: message = "Include at least two observed categories in each variable."
                }
                throw EditError(message)
            case .zeroVariance:
                let detail: String
                switch method {
                case .pairedT: detail = "All paired differences are the same."
                case .oneWayANOVA: detail = "There is no variation within any group."
                case .welchT: detail = "Neither group has variation."
                default: detail = "All measurements are the same."
                }
                throw EditError("\(detail) Check the inputs or report a descriptive summary instead.")
            case .invalidConfidenceLevel: throw EditError("Enter a confidence level strictly between 0% and 100%.")
            case .tooManyCells: throw EditError("The contingency table would exceed one million cells. Review the category columns or narrow the row scope.")
            case .mismatchedRows, .nonFiniteInput: throw EditError("Select complete, finite inputs for this study.")
            case .numericalOverflow: throw EditError("The calculation is outside the supported numeric range. Review the inputs or use a more suitable scale.")
            }
        }
    }

    private func evaluate(
        _ data: StudyData, method: StatisticsStudyMethod, settings: [String: StudySetting]
    ) throws -> StudyResult {
        let values = data.numeric[.response] ?? []
        let labels = data.categorical[.group] ?? []
        switch method {
        case .groupedSummary, .oneWayANOVA:
            let groups: [InferenceGroup]
            var result = StudyResult(counts: data.counts)
            if method == .oneWayANOVA {
                let anova = try Inference.oneWayANOVA(values, groups: labels)
                groups = anova.groups
                result.tests = [.init(name: "Omnibus F", statistic: anova.statistic,
                                      df: Double(anova.numeratorDF), pValue: anova.pValue)]
                result.quantities = [.init(id: "denominatorDF", label: "Denominator df", value: Double(anova.denominatorDF))]
                result.effectSizes = [.init(id: "etaSquared", label: "η² (between-group / total variation)", value: anova.etaSquared)]
            } else {
                groups = try Inference.groupedSummary(values, groups: labels)
            }
            result.groups = groups.map {
                .init(label: $0.label, n: $0.count, mean: $0.mean, sd: $0.sampleSD,
                      median: $0.median, unit: data.units[.response])
            }
            let groupIndexes = Dictionary(uniqueKeysWithValues: groups.enumerated().map { ($0.element.label, Double($0.offset)) })
            result.diagnostics = [.init(kind: "groupedMeasurements", series: [
                "row": data.rows.map(Double.init), "measurement": values,
                "groupIndex": labels.compactMap { groupIndexes[$0] },
                "minimum": groups.map(\.minimum), "q1": groups.map(\.firstQuartile),
                "q3": groups.map(\.thirdQuartile), "maximum": groups.map(\.maximum),
            ], rowLabels: groups.map(\.label))]
            return result
        case .chiSquare:
            let chi = try Inference.chiSquareIndependence(data.categorical[.first] ?? [], data.categorical[.second] ?? [])
            let warnings: [StudyWarning] = chi.hasSparseExpectedCounts ? [
                .init(code: "sparseExpectedCounts",
                      message: "Expected counts are sparse (\(chi.expectedBelowFive) below 5, \(chi.expectedBelowOne) below 1). The chi-square approximation may be unreliable.")
            ] : []
            return StudyResult(
                tests: [.init(name: "Pearson χ²", statistic: chi.statistic, df: Double(chi.degreesOfFreedom), pValue: chi.pValue)],
                effectSizes: [.init(id: "cramersV", label: "Cramér’s V (strength of association)", value: chi.cramersV)],
                diagnostics: [.init(kind: "contingency", series: [
                    "observed": chi.observed.flatMap { $0.map(Double.init) }, "expected": chi.expected.flatMap { $0 },
                ], rowLabels: chi.rowLabels, columnLabels: chi.columnLabels)],
                warnings: warnings, counts: data.counts)
        case .oneSampleT, .welchT, .pairedT:
            return try evaluateT(data, method: method, settings: settings)
        }
    }

    private func evaluateT(
        _ data: StudyData, method: StatisticsStudyMethod, settings: [String: StudySetting]
    ) throws -> StudyResult {
        let confidence = try number(settings, key: StatisticsStudyMethod.confidence, default: 0.95)
        let alternative: TestAlternative
        let tailLabel: String
        switch settings[StatisticsStudyMethod.tail] ?? .choice("twoSided") {
        case .choice("twoSided"): (alternative, tailLabel) = (.twoSided, "two-sided")
        case .choice("less"): (alternative, tailLabel) = (.less, "less than")
        case .choice("greater"): (alternative, tailLabel) = (.greater, "greater than")
        default: throw EditError("Choose a valid alternative for the t-test.")
        }

        let result: TTestResult
        let contrast: String
        let effect: String
        let unit: String?
        let groups: [StudyGroupSummary]
        var quantities: [StudyQuantity] = []
        switch method {
        case .oneSampleT:
            let reference = try number(settings, key: StatisticsStudyMethod.nullMean, default: 0)
            result = try Inference.oneSampleT(data.numeric[.response] ?? [], nullMean: reference,
                                              confidence: confidence, alternative: alternative)
            contrast = "Mean"
            effect = "Cohen’s d (mean − reference, divided by sample SD)"
            unit = data.units[.response]
            groups = [.init(label: "Measurements", n: data.counts.used)]
            quantities = [.init(id: "referenceMean", label: "Reference mean", value: reference, unit: unit)]
        case .pairedT:
            let firstUnit = data.units[.first], secondUnit = data.units[.second]
            guard firstUnit == secondUnit else {
                throw EditError("Give both measurement columns the same units before comparing pairs.")
            }
            result = try Inference.pairedT(data.numeric[.first] ?? [], data.numeric[.second] ?? [],
                                           confidence: confidence, alternative: alternative)
            contrast = "Mean paired difference (first − second)"
            effect = "Cohen’s d_z (mean paired difference / SD of differences)"
            unit = firstUnit
            groups = [.init(label: "Complete pairs", n: data.counts.used)]
        case .welchT:
            guard data.groupOrder.count == 2 else {
                throw EditError("Welch’s test needs exactly two observed groups. Review the group column or narrow the row scope.")
            }
            guard case .choice(let first)? = settings[StatisticsStudyMethod.firstGroup],
                  case .choice(let second)? = settings[StatisticsStudyMethod.secondGroup],
                  first != second, data.groupOrder.contains(first), data.groupOrder.contains(second)
            else { throw EditError("Choose two distinct observed groups to set the order of the comparison.") }
            let rows = zip(data.categorical[.group] ?? [], data.numeric[.response] ?? [])
            let a = rows.filter { $0.0 == first }.map(\.1), b = rows.filter { $0.0 == second }.map(\.1)
            result = try Inference.welchT(a, b, confidence: confidence, alternative: alternative)
            contrast = "Mean difference (\(first) − \(second))"
            effect = "Cohen’s d (mean difference / pooled sample SD)"
            unit = data.units[.response]
            groups = [.init(label: first, n: a.count), .init(label: second, n: b.count)]
        default:
            throw EditError("Choose a t-test method.")
        }
        return StudyResult(
            estimate: .init(label: contrast, value: result.estimate, unit: unit, lower: result.interval.lower,
                            upper: result.interval.upper, level: result.interval.level),
            quantities: quantities,
            tests: [.init(name: "t (\(tailLabel))", statistic: result.statistic,
                          df: result.degreesOfFreedom, pValue: result.pValue)],
            effectSizes: [.init(id: method == .pairedT ? "cohensDz" : "cohensD", label: effect, value: result.standardizedEffect)],
            groups: groups, counts: data.counts)
    }

    private func number(_ settings: [String: StudySetting], key: String, default value: Double) throws -> Double {
        guard case .number(let setting) = settings[key] ?? .number(value), setting.isFinite else {
            throw EditError("Enter a finite number for the method setting.")
        }
        return setting
    }
}
