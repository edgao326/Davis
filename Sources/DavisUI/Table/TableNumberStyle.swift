import DavisCore
import Foundation

enum TableNumberStyle: String, CaseIterable {
    case automatic, decimal, scientific, significant

    init(format: ColumnFormat) {
        switch format {
        case .decimal: self = .decimal
        case .scientific: self = .scientific
        case .significant, .automatic: self = .significant
        default: self = .automatic
        }
    }

    var title: String {
        switch self {
        case .automatic: return String(localized: "Automatic")
        case .decimal: return String(localized: "Decimal")
        case .scientific: return String(localized: "Scientific")
        case .significant: return String(localized: "Significant digits")
        }
    }

    var countsPlaces: Bool { self == .automatic || self == .decimal }
    var range: ClosedRange<Int> { countsPlaces ? 0...15 : 1...15 }

    var digitsTitle: String {
        countsPlaces ? String(localized: "Decimal places") : String(localized: "Significant digits")
    }

    static func digits(for format: ColumnFormat) -> Int {
        switch format {
        case .automatic(let digits), .significant(let digits): return digits
        case .automaticDecimal(let places), .decimal(let places): return places
        case .scientific(let places): return places + 1
        default: return 6
        }
    }

    func format(digits: Int) -> ColumnFormat {
        let digits = min(max(digits, range.lowerBound), range.upperBound)
        switch self {
        case .automatic: return .automaticDecimal(places: digits)
        case .decimal: return .decimal(places: digits)
        case .scientific: return .scientific(places: digits - 1)
        case .significant: return .significant(digits: digits)
        }
    }
}
