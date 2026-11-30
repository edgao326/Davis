import DavisCore
import DavisFormula
import Foundation

/// Evaluates a `FunctionSource` (Cartesian, parametric, polar) through `Formula` (part-3 M2).
public enum FunctionSampler {
    private struct SingleVarContext: EvaluationContext {
        let name: String
        let value: Double
        let row: Int
        let rowCount: Int

        func variable(_ varName: String) -> Double? {
            if varName == name || varName == "x" || varName == "t" { return value }
            if varName == "i" { return Double(row + 1) }
            if varName == "n" { return Double(rowCount) }
            return nil
        }
        func column(named name: String, row: Int) -> ColumnLookup { .missing }
        func tableColumn(table: String, column: String, row: Int) -> ColumnLookup { .missing }
        func cell(i: Int, j: Int) -> Double { .nan }
    }

    public static func validate(_ source: FunctionSource) throws {
        let expressions: [String]
        let from: Double
        let to: Double
        let count: Int
        switch source {
        case .cartesian(let expression, let lo, let hi, let points):
            (expressions, from, to, count) = ([expression], lo, hi, points)
        case .parametric(let x, let y, let lo, let hi, let points):
            (expressions, from, to, count) = ([x, y], lo, hi, points)
        case .polar(let r, let theta, let lo, let hi, let points):
            (expressions, from, to, count) = (
                theta.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? [r] : [r, theta],
                lo, hi, points)
        }
        guard from.isFinite, to.isFinite, to > from, (to - from).isFinite else {
            throw EditError("Enter finite, increasing range limits.")
        }
        guard (2...10_000).contains(count) else {
            throw EditError("Enter a sample count from 2 to 10,000.")
        }
        let context = SingleVarContext(name: "x", value: from, row: 0, rowCount: count)
        for expression in expressions {
            try Formula(expression).validate(context)
        }
    }

    public static func sample(_ source: FunctionSource) -> [(x: Double, y: Double)] {
        switch source {
        case .cartesian(let expr, let from, let to, let count):
            let n = max(2, count)
            guard let formula = try? Formula(expr) else { return [] }
            let step = (to - from) / Double(n - 1)
            return (0..<n).map { i in
                let x = from + Double(i) * step
                let y = formula.evaluate(SingleVarContext(name: "x", value: x, row: i, rowCount: n))
                return (x, y)
            }

        case .parametric(let xExpr, let yExpr, let from, let to, let count):
            let n = max(2, count)
            guard let fx = try? Formula(xExpr), let fy = try? Formula(yExpr) else { return [] }
            let step = (to - from) / Double(n - 1)
            return (0..<n).map { i in
                let t = from + Double(i) * step
                let ctx = SingleVarContext(name: "t", value: t, row: i, rowCount: n)
                return (fx.evaluate(ctx), fy.evaluate(ctx))
            }

        case .polar(let rExpr, let thetaExpr, let from, let to, let count):
            let n = max(2, count)
            guard let fr = try? Formula(rExpr) else { return [] }
            let fTheta = thetaExpr.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                ? nil : (try? Formula(thetaExpr))
            let step = (to - from) / Double(n - 1)
            return (0..<n).map { i in
                let t = from + Double(i) * step
                let ctx = SingleVarContext(name: "t", value: t, row: i, rowCount: n)
                let r = fr.evaluate(ctx)
                let theta = fTheta?.evaluate(ctx) ?? t
                return (r * cos(theta), r * sin(theta))
            }
        }
    }
}
