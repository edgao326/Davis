import Foundation

public struct FormulaError: Error, Equatable, CustomStringConvertible, LocalizedError {
    public var message: String
    public var range: Range<Int>

    public init(_ message: String, range: Range<Int>) {
        self.message = message
        self.range = range
    }

    public var description: String { message }
    public var errorDescription: String? { message }
}
