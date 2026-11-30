import DavisCore
import Foundation

/// Reads legacy SciDAVis `.sciprj` and `.sciprj.gz` project files into a Davis
/// `ProjectState` plus a `LegacyImportReport` (architecture §9.3, Part 4 M6).
public enum SciprjReader {
    public static func read(url: URL) throws -> (ProjectState, LegacyImportReport) {
        let data: Data
        if url.pathExtension.lowercased() == "gz" {
            data = try decompressGzip(url: url)
        } else {
            data = try Data(contentsOf: url)
        }
        guard let text = String(data: data, encoding: .utf8) ?? String(data: data, encoding: .isoLatin1) else {
            throw SciprjError.invalidHeader
        }
        return try read(text: text)
    }

    public static func read(text: String) throws -> (ProjectState, LegacyImportReport) {
        let lines = text.replacingOccurrences(of: "\r\n", with: "\n")
            .split(separator: "\n", omittingEmptySubsequences: false).map(String.init)
        guard let first = lines.first?.trimmingCharacters(in: .whitespaces),
            first.hasPrefix("SciDAVis "), first.contains("project file")
        else {
            throw SciprjError.invalidHeader
        }

        let version = first
            .replacingOccurrences(of: "SciDAVis ", with: "")
            .replacingOccurrences(of: " project file", with: "")
            .trimmingCharacters(in: .whitespaces)

        var state = ProjectState()
        var report = LegacyImportReport(scidavisVersion: version)
        var notImported: Set<String> = []
        var folderStack: [UUID] = [state.rootFolder]
        var tablesByName: [String: Table] = [:]
        var surfaces: [(UUID, UUID, [String])] = []

        var i = 1
        while i < lines.count {
            let trimmed = lines[i].trimmingCharacters(in: .whitespaces)
            switch trimmed {
            case "<table>":
                guard let endIdx = findClosingTag("</table>", from: i + 1, in: lines) else {
                    throw SciprjError.truncatedFile("missing </table>")
                }
                let block = lines[(i + 1)..<endIdx]
                if let xmlStart = block.firstIndex(where: { $0.trimmingCharacters(in: .whitespaces).hasPrefix("<table") }) {
                    let xmlEnd = block[xmlStart...].lastIndex(where: { $0.contains("</table>") }) ?? (block.endIndex - 1)
                    let xml = block[xmlStart...xmlEnd].joined(separator: "\n")
                    let parsed = try SciprjTableXML.parseTable(xml: xml)
                    let tbl = parsed.table
                    state.tables[tbl.id] = tbl
                    state.folders[folderStack.last ?? state.rootFolder]?.children.append(.table(tbl.id))
                    tablesByName[tbl.name] = tbl
                    report.tablesImported += 1
                    for (colID, expr) in parsed.formulas {
                        _ = try? state.addDerivation(
                            name: "Formula",
                            spec: .columnFormula(ColumnFormulaSpec(table: tbl.id, column: colID, expression: expr)))
                    }
                    for unparsed in parsed.unparsedFormulas {
                        report.warnings.append(unparsed)
                        notImported.insert("unparsed column formula")
                    }
                } else {
                    throw SciprjError.truncatedFile("missing <table ...> XML inside <table> block")
                }
                i = endIdx + 1

            case "<matrix>":
                guard let endIdx = findClosingTag("</matrix>", from: i + 1, in: lines) else {
                    throw SciprjError.truncatedFile("missing </matrix>")
                }
                let block = lines[(i + 1)..<endIdx]
                if let xmlStart = block.firstIndex(where: { $0.trimmingCharacters(in: .whitespaces).hasPrefix("<matrix") }) {
                    let xmlEnd = block[xmlStart...].lastIndex(where: { $0.contains("</matrix>") }) ?? (block.endIndex - 1)
                    let xml = block[xmlStart...xmlEnd].joined(separator: "\n")
                    let mat = try SciprjTableXML.parseMatrix(xml: xml)
                    state.matrices[mat.id] = mat
                    state.folders[folderStack.last ?? state.rootFolder]?.children.append(.matrix(mat.id))
                    report.matricesImported += 1
                } else {
                    throw SciprjError.truncatedFile("missing <matrix ...> XML")
                }
                i = endIdx + 1

            case "<multiLayer>":
                guard let endIdx = findClosingTag("</multiLayer>", from: i + 1, in: lines) else {
                    throw SciprjError.truncatedFile("missing </multiLayer>")
                }
                let block = Array(lines[(i + 1)..<endIdx])
                let fig = SciprjGraph.parseMultiLayer(
                    lines: block, tablesByName: tablesByName, notImported: &notImported)
                state.figures[fig.id] = fig
                state.folders[folderStack.last ?? state.rootFolder]?.children.append(.figure(fig.id))
                report.figuresImported += 1
                i = endIdx + 1

            case "<SurfacePlot>", "<Graph3D>", "<graph3D>":
                let closing = "</" + trimmed.dropFirst()
                guard let end = findClosingTag(closing, from: i + 1, in: lines) else {
                    throw SciprjError.truncatedFile("missing \(closing)")
                }
                let id = UUID()
                let folder = folderStack.last ?? state.rootFolder
                state.folders[folder]?.children.append(.figure(id))
                surfaces.append((id, folder, Array(lines[(i + 1)..<end])))
                i = end + 1

            case "<note>":
                guard let endIdx = findClosingTag("</note>", from: i + 1, in: lines) else {
                    throw SciprjError.truncatedFile("missing </note>")
                }
                let block = Array(lines[(i + 1)..<endIdx])
                let name = block.first?.split(separator: "\t").first.map(String.init) ?? "Note"
                let body = block.dropFirst().filter {
                    !$0.hasPrefix("geometry\t") && !$0.hasPrefix("WindowLabel\t")
                }.joined(separator: "\n")
                let note = Note(id: UUID(), name: name, text: body)
                state.notes[note.id] = note
                state.folders[folderStack.last ?? state.rootFolder]?.children.append(.note(note.id))
                report.notesImported += 1
                i = endIdx + 1

            case "</folder>":
                if folderStack.count > 1 { folderStack.removeLast() }
                i += 1

            default:
                if trimmed.hasPrefix("<folder>") {
                    let fname = String(trimmed.dropFirst("<folder>".count))
                        .split(separator: "\t").first.map(String.init)?
                        .trimmingCharacters(in: .whitespaces) ?? "Folder"
                    let fid = (try? state.addFolder(name: fname.isEmpty ? "Folder" : fname, in: folderStack.last))
                        ?? state.rootFolder
                    folderStack.append(fid)
                }
                i += 1
            }
        }

        for (id, folder, block) in surfaces {
            if let figure = SciprjGraph3D.parse(
                id: id, lines: block, tables: tablesByName, matrices: state.matrices.values,
                notImported: &notImported
            ) {
                state.figures[id] = figure
                report.figuresImported += 1
            } else {
                state.folders[folder]?.children.removeAll { $0 == .figure(id) }
                notImported.insert("unsupported or missing 3D plot source")
            }
        }
        report.notImported = notImported.sorted()
        return (state, report)
    }

    private static func findClosingTag(_ tag: String, from start: Int, in lines: [String]) -> Int? {
        for idx in start..<lines.count {
            if lines[idx].trimmingCharacters(in: .whitespaces) == tag {
                return idx
            }
        }
        return nil
    }

    private static func decompressGzip(url: URL) throws -> Data {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/gzip")
        proc.arguments = ["-dc", url.path]
        let outPipe = Pipe()
        let errPipe = Pipe()
        proc.standardOutput = outPipe
        proc.standardError = errPipe
        try proc.run()
        let data = outPipe.fileHandleForReading.readDataToEndOfFile()
        proc.waitUntilExit()
        if proc.terminationStatus != 0 {
            let err = String(data: errPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
            throw SciprjError.decompressionFailed(err.trimmingCharacters(in: .whitespacesAndNewlines))
        }
        return data
    }
}
