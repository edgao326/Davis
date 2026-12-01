public enum StatisticsStudyMethod: String, CaseIterable {
    case groupedSummary = "statistics.groupedSummary"
    case oneSampleT = "statistics.oneSampleT"
    case welchT = "statistics.welchT"
    case pairedT = "statistics.pairedT"
    case oneWayANOVA = "statistics.oneWayANOVA"
    case chiSquare = "statistics.chiSquare"

    public var id: StudyMethodID { StudyMethodID(rawValue: rawValue) }

    public static let firstGroup = "firstGroup"
    public static let secondGroup = "secondGroup"
    public static let nullMean = "nullMean"
    public static let confidence = "confidence"
    public static let tail = "tail"

    public var descriptor: StudyMethodDescriptor {
        let response = StudyRoleRequirement(role: .response, label: "Measurement", kind: .numeric)
        let group = StudyRoleRequirement(role: .group, label: "Group labels", kind: .categorical)
        let inference: [StudySettingDescriptor] = [
            .init(key: Self.confidence, label: "Confidence level", default: .number(0.95)),
            .init(key: Self.tail, label: "Alternative", default: .choice("twoSided"),
                  choices: ["twoSided", "less", "greater"]),
        ]
        switch self {
        case .groupedSummary:
            return .init(id: id, question: .summarizeByGroup, title: "Grouped Summary",
                         roles: [response, group], whyText: "Describe each group separately without testing a hypothesis.")
        case .oneSampleT:
            return .init(id: id, question: .compareWithValue, title: "One-Sample t-Test", roles: [response],
                         settings: [.init(key: Self.nullMean, label: "Reference mean", default: .number(0))] + inference,
                         whyText: "Tests the null hypothesis that the population mean equals the reference mean.")
        case .welchT:
            return .init(id: id, question: .compareTwoGroups, title: "Welch Independent t-Test",
                         roles: [response, group], settings: [
                            .init(key: Self.firstGroup, label: "First group", default: .choice("")),
                            .init(key: Self.secondGroup, label: "Second group", default: .choice("")),
                         ] + inference,
                         whyText: "Tests whether two independent population means are equal, without assuming equal variances.")
        case .pairedT:
            return .init(id: id, question: .compareTwoGroups, title: "Paired t-Test",
                         roles: [.init(role: .first, label: "First measurement", kind: .numeric),
                                 .init(role: .second, label: "Second measurement", kind: .numeric)],
                         settings: inference,
                         whyText: "Tests whether the population mean of the within-pair differences (first minus second) is zero.")
        case .oneWayANOVA:
            return .init(id: id, question: .compareGroups, title: "One-Way ANOVA",
                         roles: [response, group], whyText: "Tests whether all group population means are equal. It does not identify which groups differ.")
        case .chiSquare:
            return .init(id: id, question: .testAssociation, title: "Chi-Square Test of Independence",
                         roles: [.init(role: .first, label: "Row category", kind: .categorical),
                                 .init(role: .second, label: "Column category", kind: .categorical)],
                         whyText: "Tests whether two categorical variables are independent, not whether one causes the other.")
        }
    }

    public var assumptions: String {
        switch self {
        case .groupedSummary: return "Make sure the group labels consistently identify the groups you intend to compare."
        case .oneSampleT: return "Observations should be independent. For small samples, check for strong skew or outliers."
        case .welchT: return "Observations should be independent within and between groups. For small samples, check each group for strong skew or outliers."
        case .pairedT: return "Each row must contain a real matched pair. Pairs should be independent; for small samples, inspect the paired differences for strong skew or outliers."
        case .oneWayANOVA: return "Observations should be independent, with roughly normal errors within groups and similar group variances."
        case .chiSquare: return "Each observation should be independent and belong to exactly one category in each variable. Check the expected counts before interpreting the p-value."
        }
    }
}
