import DavisFormula
import DavisNumerics
import Foundation

/// Generates the four live Reference Handbook pages from `CommandRegistry.standard`,
/// `FunctionLibrary.all`, and `BuiltinModel.allCases` (docs/04-instruction-and-samples.md §6.2).
public enum HandbookGenerator {
    public static func generatedPages() -> [(filename: String, content: String)] {
        [
            ("reference-menus.md", menusPage()),
            ("reference-shortcuts.md", shortcutsPage()),
            ("reference-functions.md", functionsPage()),
            ("reference-fit-models.md", fitModelsPage()),
        ]
    }

    public static func menusPage() -> String {
        var lines: [String] = [
            "---",
            "title: Menus",
            "summary: Every menu command in Davis, grouped by menu bar item.",
            "keywords: menus, commands, file, edit, view, table, plot, figure, analysis, statistics, window, help",
            "---",
            "",
            "Every menu command is also available from the command palette (**⌘K**).",
            "",
        ]
        let all = CommandRegistry.standard.commands
        let order = ["File", "Edit", "View", "Table", "Matrix", "Plot", "Figure", "Analysis", "Statistics", "Window", "Help"]
        for top in order {
            let group = all.filter { $0.menuPath.first == top }
            guard !group.isEmpty else { continue }
            lines.append("## \(top)")
            lines.append("")
            lines.append("| Command | Path | Shortcut |")
            lines.append("|---|---|---|")
            for cmd in group {
                let path = cmd.menuPath.joined(separator: " ▸ ")
                let key = cmd.shortcutText ?? "—"
                lines.append("| \(cmd.title) | \(path) | \(key) |")
            }
            if top == "Figure" {
                lines.append("")
                lines.append("To use a secondary scale, select a series and choose **Top** or **Right** under")
                lines.append("**Format ▸ Series ▸ Axis Assignment**. These controls are in the inspector, not the Figure menu.")
            }
            lines.append("")
        }
        return lines.joined(separator: "\n")
    }

    public static func shortcutsPage() -> String {
        var lines: [String] = [
            "---",
            "title: Keyboard shortcuts",
            "summary: Every keyboard shortcut bound in Davis.",
            "keywords: keyboard, shortcuts, hotkeys, keys",
            "---",
            "",
            "Press **⌘K** at any time to search all commands by name.",
            "",
            "| Shortcut | Command | Menu |",
            "|---|---|---|",
        ]
        let withKeys = CommandRegistry.standard.commands.filter {
            !($0.shortcutText?.isEmpty ?? true)
        }
        for cmd in withKeys {
            let key = cmd.shortcutText ?? ""
            let path = cmd.menuPath.joined(separator: " ▸ ")
            lines.append("| `\(key)` | \(cmd.title) | \(path) |")
        }
        lines.append("")
        return lines.joined(separator: "\n")
    }

    public static func functionsPage() -> String {
        var lines: [String] = [
            "---",
            "title: Function reference",
            "summary: Every built-in function available in column, matrix, and curve formulas.",
            "keywords: functions, formula, sin, cos, exp, log, bessel, gamma, erf, col, cell",
            "---",
            "",
            "Use these functions in table column formulas, matrix formulas, function plots, and custom fit expressions. See [Writing formulas](formulas-writing) for column variables and operators.",
            "",
        ]
        for cat in FunctionCategory.allCases {
            let items = FunctionLibrary.all.filter { $0.category == cat }
            guard !items.isEmpty else { continue }
            lines.append("## \(cat.rawValue)")
            lines.append("")
            lines.append("| Signature | Description | Example |")
            lines.append("|---|---|---|")
            for fn in items {
                let summary = fn.summary.replacingOccurrences(of: "|", with: "/")
                lines.append("| `\(fn.signature)` | \(summary) | `\(fn.example)` |")
            }
            lines.append("")
        }
        return lines.joined(separator: "\n")
    }

    public static func fitModelsPage() -> String {
        var lines: [String] = [
            "---",
            "title: Fit models",
            "summary: Built-in regression and nonlinear fit models with formulas and parameters.",
            "keywords: fit, models, linear, polynomial, exponential, decay, boltzmann, gaussian, lorentz, multipeak",
            "---",
            "",
            "Built-in models compute automatic initial parameter guesses before running Levenberg–Marquardt optimization. See [Fitting a built-in model](analysis-fit-builtin).",
            "",
            "| Model | Formula | Parameters |",
            "|---|---|---|",
        ]
        for model in BuiltinModel.allCases {
            let name = modelDisplayName(model)
            let params = model.parameterNames.joined(separator: ", ")
            lines.append("| \(name) | `\(model.formula)` | `\(params)` |")
        }
        lines.append("")
        return lines.joined(separator: "\n")
    }

    private static func modelDisplayName(_ model: BuiltinModel) -> String {
        switch model {
        case .linear: return "Linear"
        case .polynomial(let order): return "Polynomial (order \(order))"
        case .expGrowth: return "Exponential growth"
        case .expDecay1: return "Exponential decay (1st order)"
        case .expDecay2: return "Exponential decay (2nd order)"
        case .expDecay3: return "Exponential decay (3rd order)"
        case .boltzmann: return "Boltzmann sigmoidal"
        case .gauss: return "Gaussian (area)"
        case .gaussAmp: return "Gaussian (amplitude)"
        case .lorentz: return "Lorentzian"
        case .multiGauss(let n): return "Multi-peak Gaussian (\(n) peaks)"
        case .multiLorentz(let n): return "Multi-peak Lorentzian (\(n) peaks)"
        }
    }
}
