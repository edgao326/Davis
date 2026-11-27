import DavisCore
import Foundation

/// Parses figure label markup (UI §9, part-3 M1) into a `TextBlock` of runs.
///
/// Supported syntax:
/// - `^{…}` superscript (+35% baseline shift, 70% font size)
/// - `_{…}` subscript (-15% baseline shift, 70% font size)
/// - `**…**` bold, `*…*` italic
/// - `\name` Greek lower/upper case and `\pm`, `\times`, `\cdot`, `\degree`, `\infty`
/// - `\*`, `\_`, `\^`, `\\` literal characters; unknown `\name` stays as typed
public enum LabelMarkup {
    static func parse(
        _ source: String, font: FigureFont?, fontSize: Double, fontFamily: String,
        color: RGBA = .black, bold: Bool = false
    ) -> TextBlock {
        parse(
            source, fontSize: font?.size ?? fontSize, fontFamily: font?.family ?? fontFamily,
            color: color, bold: font?.bold ?? bold, italic: font?.italic ?? false)
    }

    private static let symbols: [String: String] = [
        // Lowercase Greek
        "alpha": "α", "beta": "β", "gamma": "γ", "delta": "δ", "epsilon": "ε",
        "zeta": "ζ", "eta": "η", "theta": "θ", "iota": "ι", "kappa": "κ",
        "lambda": "λ", "mu": "μ", "nu": "ν", "xi": "ξ", "omicron": "ο",
        "pi": "π", "rho": "ρ", "sigma": "σ", "tau": "τ", "upsilon": "υ",
        "phi": "φ", "chi": "χ", "psi": "ψ", "omega": "ω",
        // Uppercase Greek
        "Alpha": "Α", "Beta": "Β", "Gamma": "Γ", "Delta": "Δ", "Epsilon": "Ε",
        "Zeta": "Ζ", "Eta": "Η", "Theta": "Θ", "Iota": "Ι", "Kappa": "Κ",
        "Lambda": "Λ", "Mu": "Μ", "Nu": "Ν", "Xi": "Ξ", "Omicron": "Ο",
        "Pi": "Π", "Rho": "Ρ", "Sigma": "Σ", "Tau": "Τ", "Upsilon": "Υ",
        "Phi": "Φ", "Chi": "Χ", "Psi": "Ψ", "Omega": "Ω",
        // Math symbols
        "pm": "±", "times": "×", "cdot": "·", "degree": "°", "infty": "∞",
    ]

    public static func parse(
        _ source: String, fontSize: Double, fontFamily: String = "Helvetica Neue",
        color: RGBA = .black, bold: Bool = false, italic: Bool = false
    ) -> TextBlock {
        var runs: [TextRun] = []
        let chars = Array(source)
        var i = 0
        parseSegment(
            chars, index: &i, stop: nil, fontSize: fontSize,
            bold: bold, italic: italic, baselineShift: 0, into: &runs)
        return TextBlock(runs: coalesced(runs), fontFamily: fontFamily, color: color)
    }

    private static func parseSegment(
        _ chars: [Character], index i: inout Int, stop: Character?,
        fontSize: Double, bold: Bool, italic: Bool, baselineShift: Double,
        into runs: inout [TextRun]
    ) {
        var buffer = ""
        func flush() {
            if !buffer.isEmpty {
                runs.append(
                    TextRun(
                        text: buffer, fontSize: fontSize, bold: bold, italic: italic,
                        baselineShift: baselineShift))
                buffer = ""
            }
        }

        while i < chars.count {
            let ch = chars[i]
            if let stop, ch == stop {
                i += 1
                break
            }

            if ch == "\\" {
                i += 1
                if i >= chars.count {
                    buffer.append("\\")
                    break
                }
                let next = chars[i]
                if next == "*" || next == "_" || next == "^" || next == "\\" {
                    buffer.append(next)
                    i += 1
                } else if next.isLetter {
                    let start = i
                    while i < chars.count, chars[i].isLetter { i += 1 }
                    let name = String(chars[start..<i])
                    if let mapped = symbols[name] {
                        buffer.append(mapped)
                    } else {
                        buffer.append("\\")
                        buffer.append(name)
                    }
                } else {
                    buffer.append("\\")
                    buffer.append(next)
                    i += 1
                }
                continue
            }

            if (ch == "^" || ch == "_"), i + 1 < chars.count, chars[i + 1] == "{" {
                flush()
                let isSuper = ch == "^"
                i += 2
                let shift = baselineShift + fontSize * (isSuper ? 0.35 : -0.15)
                parseSegment(
                    chars, index: &i, stop: "}", fontSize: fontSize * 0.7,
                    bold: bold, italic: italic, baselineShift: shift, into: &runs)
                continue
            }

            if ch == "*" {
                if i + 1 < chars.count, chars[i + 1] == "*",
                    let close = findClosing(chars, from: i + 2, double: true)
                {
                    flush()
                    i += 2
                    let inner = Array(chars[i..<close])
                    var innerIdx = 0
                    parseSegment(
                        inner, index: &innerIdx, stop: nil, fontSize: fontSize,
                        bold: true, italic: italic, baselineShift: baselineShift, into: &runs)
                    i = close + 2
                    continue
                }
                if let close = findClosing(chars, from: i + 1, double: false) {
                    flush()
                    i += 1
                    let inner = Array(chars[i..<close])
                    var innerIdx = 0
                    parseSegment(
                        inner, index: &innerIdx, stop: nil, fontSize: fontSize,
                        bold: bold, italic: true, baselineShift: baselineShift, into: &runs)
                    i = close + 1
                    continue
                }
            }

            buffer.append(ch)
            i += 1
        }
        flush()
    }

    private static func findClosing(_ chars: [Character], from start: Int, double: Bool) -> Int? {
        var j = start
        while j < chars.count {
            if chars[j] == "\\" {
                j += 2
                continue
            }
            if double {
                if j + 1 < chars.count, chars[j] == "*", chars[j + 1] == "*", j > start {
                    return j
                }
            } else if chars[j] == "*", j > start {
                return j
            }
            j += 1
        }
        return nil
    }

    private static func coalesced(_ runs: [TextRun]) -> [TextRun] {
        var result: [TextRun] = []
        for run in runs where !run.text.isEmpty {
            if let last = result.last,
                last.fontSize == run.fontSize,
                last.bold == run.bold,
                last.italic == run.italic,
                last.baselineShift == run.baselineShift
            {
                result[result.count - 1].text += run.text
            } else {
                result.append(run)
            }
        }
        return result
    }
}
