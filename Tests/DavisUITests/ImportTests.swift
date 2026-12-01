import AppKit
import DavisCore
import DavisIO
import Foundation
import Observation
import Testing

@testable import DavisUI

@Suite("ImportPreviewModelTests")
struct ImportPreviewModelTests {
    @MainActor
    @Test func pastePreviewObservesClipboardChangesAndHandlesStaleInvocations() async throws {
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        let clipboard = PastePreviewClipboard(pasteboard: pasteboard)
        let registry = CommandRegistry()
        CommandDefinitions.preparationCommands(into: registry, clipboard: clipboard)
        let command = try #require(registry.command("edit.pastePreview"))
        let workspace = WorkspaceModel()
        let context = CommandContext(project: ProjectModel(), workspace: workspace, window: nil)

        await confirmation("Clipboard changes invalidate command availability") { changed in
            withObservationTracking {
                #expect(!command.isEnabled(context).isEnabled)
            } onChange: { changed() }
            pasteboard.clearContents()
            #expect(pasteboard.setString("12\t15", forType: .string))
            clipboard.refresh()
        }
        #expect(command.isEnabled(context).isEnabled)
        #expect(CommandRegistry.run(command.id, registry: registry, context: context))
        #expect(workspace.importModel?.preview?.totalRowCount == 1)

        workspace.importModel = nil
        pasteboard.clearContents()
        command.run(context)
        #expect(workspace.importModel == nil)
        #expect(!workspace.hint.isEmpty)
        #expect(!command.isEnabled(context).isEnabled)
    }
    private func numbers(_ column: Column) -> [Double] {
        guard case .number(let a) = column.values else { return [] }
        return a
    }

    private func texts(_ column: Column) -> [String] {
        guard case .text(let a) = column.values else { return [] }
        return a
    }

    @Test func changingSeparatorAndHeaderUpdatesPreview() {
        let data = Data("a;b\n1;2\n3;4\n".utf8)
        let model = ImportPreviewModel(
            files: [ImportFile(name: "sample", data: data)],
            useSavedDefaults: false)
        #expect(model.preview?.columns.count == 2)
        #expect(model.preview?.columns.map { $0.column.name } == ["a", "b"])
        #expect(model.preview?.totalRowCount == 2)

        model.firstRowIsHeader = false
        #expect(model.preview?.totalRowCount == 3)
        #expect(model.preview?.columns.map { $0.column.name } == ["A", "B"])

        model.separatorChoice = .comma
        #expect(model.preview?.columns.count == 1)

        model.separatorChoice = .semicolon
        model.firstRowIsHeader = true
        #expect(model.preview?.columns.count == 2)
        #expect(model.preview?.totalRowCount == 2)
    }

    @Test func overridingColumnTypeAndRole() throws {
        let body = (0..<10).map { "\($0),\($0 * 2)" }.joined(separator: "\n")
        let data = Data("x,y\n\(body)\noops,20\n".utf8)
        let model = ImportPreviewModel(
            files: [ImportFile(name: "mixed", data: data)],
            useSavedDefaults: false)
        #expect(model.preview?.columns[0].kind == .number)
        #expect(model.preview?.columns[0].unreadableRows == [10])
        #expect(model.preview?.totalUnreadable == 1)

        model.setColumnKind(.text, at: 0)
        #expect(model.preview?.columns[0].kind == .text)
        #expect(model.preview?.totalUnreadable == 0)

        model.setColumnRole(.yError, at: 1)
        let imported = try model.importTable(from: model.files[0])
        #expect(imported.columns[1].column.role == .yError)
        #expect(texts(imported.columns[0].column).last == "oops")
    }

    @Test func europeanDetectionShowsFooterNote() {
        let data = Data("x;y\n1,5;2,5\n3,5;4,5\n".utf8)
        let model = ImportPreviewModel(
            files: [ImportFile(name: "eu", data: data)],
            useSavedDefaults: false)
        #expect(model.detectedOptions.separator == .semicolon)
        #expect(model.detectedOptions.decimal == .comma)
        #expect(model.decimalChoice == .comma)
        #expect(model.detectionNote == "Semicolon separator and decimal comma detected.")
        #expect(numbers(model.preview!.columns[0].column) == [1.5, 3.5])
    }

    @Test func fileAndClipboardUseSamePreviewAndApplyOverrides() throws {
        let text = "Code\tTemperature\r\n001\tNA\r\n002\t18.5\r\n003\t19.5"
        let file = ImportFile(name: "Measurements", data: Data(text.utf8))
        let imported = ImportPreviewModel(files: [file], useSavedDefaults: false)
        let pasted = ImportPreviewModel(clipboardText: text)
        for model in [imported, pasted] {
            #expect(model.preview?.columns.map(\.kind) == [.number, .number])
            #expect(model.preview?.totalMissing == 1)
            #expect(model.preview?.columns[1].missingRows == [0])
            model.setColumnKind(.text, at: 0)
            model.setColumnRole(.label, at: 0)
            model.unitOverrides = [1: " °C "]
            let preview = try #require(model.preview)
            var state = ProjectState()
            let id = try #require(try model.apply(to: &state, targetTable: nil).first)
            let table = try #require(state.tables[id])
            #expect(table.columns.map(\.values) == preview.columns.map { $0.column.values })
            #expect(table.columns[0].values == .text(["001", "002", "003"]))
            #expect(table.columns[0].role == .label)
            #expect(table.columns[1].unit == "°C")
        }
    }

    @Test func allFourImportModes() throws {
        let data = Data("a,b\n10,20\n30,40\n".utf8)
        let file = ImportFile(name: "extra", data: data)

        // 1. New table
        var state = ProjectState()
        let baseID = try state.addTable(name: "Base", rows: 2, columns: 2)
        try state.setColumnName(table: baseID, column: 0, name: "a")
        try state.setColumnName(table: baseID, column: 1, name: "b")
        try state.setValues(table: baseID, column: 0, values: [1, 2])
        try state.setValues(table: baseID, column: 1, values: [3, 4])

        let m1 = ImportPreviewModel(files: [file], hasTargetTable: true, useSavedDefaults: false)
        m1.mode = .newTable
        let added = try m1.apply(to: &state, targetTable: baseID)
        #expect(added.count == 1)
        #expect(added[0] != baseID)
        #expect(state.tables[added[0]]?.columns.count == 2)
        #expect(numbers(state.tables[added[0]]!.columns[0]) == [10, 30])

        // 2. New columns
        let m2 = ImportPreviewModel(files: [file], hasTargetTable: true, useSavedDefaults: false)
        m2.mode = .newColumns
        _ = try m2.apply(to: &state, targetTable: baseID)
        #expect(state.tables[baseID]?.columns.count == 4)
        #expect(state.tables[baseID]?.columns.map(\.name) == ["a", "b", "a 2", "b 2"])
        #expect(numbers(state.tables[baseID]!.columns[2]) == [10, 30])

        // 3. New rows
        let m3 = ImportPreviewModel(files: [file], hasTargetTable: true, useSavedDefaults: false)
        m3.mode = .newRows
        _ = try m3.apply(to: &state, targetTable: baseID)
        #expect(state.tables[baseID]?.rowCount == 4)
        #expect(numbers(state.tables[baseID]!.columns[0]) == [1, 2, 10, 30])

        // 4. Replace current table
        let m4 = ImportPreviewModel(files: [file], hasTargetTable: true, useSavedDefaults: false)
        m4.mode = .replaceTable
        _ = try m4.apply(to: &state, targetTable: baseID)
        #expect(state.tables[baseID]?.columns.count == 2)
        #expect(state.tables[baseID]?.rowCount == 2)
        #expect(numbers(state.tables[baseID]!.columns[1]) == [20, 40])
    }

    @Test func fixturesMatchTextImporterRead() throws {
        var latin1Bytes = Data("name,value\n".utf8)
        latin1Bytes.append(contentsOf: [0x6F, 0x6C, 0xE9, 0x2C, 0x31, 0x0A])
        let mixedBody = (0..<10).map { "\($0),v\($0)" }.joined(separator: "\n")
        let fixtures: [(String, Data)] = [
            ("comma", Data("x,y\n1,2.5\n3,4.5\n".utf8)),
            ("tab", Data("1\t2\n3\t4\n".utf8)),
            ("eu", Data("x;y\n1,5;2,5\n3,5;4,5\n".utf8)),
            ("space", Data("a    b\n1    2\n10   20\n".utf8)),
            ("quoted", Data("name,note\n\"doe, john\",\"he said \"\"hi\"\"\"\n\"a\",\"b\"\n".utf8)),
            ("crlf", Data("a,b\r\n1,2\r\n3,4\r\n".utf8)),
            ("na", Data("x,y\n1,NA\n2,3\n".utf8)),
            ("date", Data("day,v\n2024-01-02,1\n2024-01-03,2\n".utf8)),
            ("junk", Data("Some free text header\nnot a table either\na,b\n1,2\n3,4\n".utf8)),
            ("latin1", latin1Bytes),
            ("mixed", Data("x,y\n\(mixedBody)\noops,3.5\n".utf8)),
        ]
        for (name, data) in fixtures {
            let directOptions = TextImporter.detect(data)
            let direct = try TextImporter.read(data, options: directOptions)
            let model = ImportPreviewModel(
                files: [ImportFile(name: name, data: data)],
                useSavedDefaults: false)
            let viaModel = try model.importTable(from: model.files[0])
            #expect(viaModel.rowCount == direct.rowCount, "rowCount for \(name)")
            #expect(viaModel.columns.count == direct.columns.count, "colCount for \(name)")
            for c in direct.columns.indices {
                #expect(viaModel.columns[c].column.name == direct.columns[c].column.name)
                #expect(viaModel.columns[c].column.role == direct.columns[c].column.role)
                #expect(viaModel.columns[c].unreadable == direct.columns[c].unreadable)
                switch (viaModel.columns[c].column.values, direct.columns[c].column.values) {
                case (.number(let a), .number(let b)), (.date(let a), .date(let b)):
                    #expect(a.count == b.count)
                    for i in a.indices {
                        if b[i].isNaN {
                            #expect(a[i].isNaN)
                        } else {
                            #expect(a[i] == b[i])
                        }
                    }
                case (.text(let a), .text(let b)):
                    #expect(a == b)
                default:
                    Issue.record("Value kind mismatch for \(name) col \(c)")
                }
            }
        }
    }

    @Test func rememberOptionsRoundTrips() throws {
        let suite = "com.example.davis.test.import.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }

        let data = Data("x,y\n1,2\n".utf8)
        let first = ImportPreviewModel(
            files: [ImportFile(name: "f", data: data)],
            defaults: defaults, useSavedDefaults: true)
        first.separatorChoice = .semicolon
        first.decimalChoice = .comma
        first.skipLines = 3
        first.rememberOptions = true
        first.saveRememberedIfNeeded()

        let second = ImportPreviewModel(
            files: [ImportFile(name: "f", data: data)],
            defaults: defaults, useSavedDefaults: true)
        #expect(second.separatorChoice == .semicolon)
        #expect(second.decimalChoice == .comma)
        #expect(second.skipLines == 3)
        #expect(second.rememberOptions)
    }
}
