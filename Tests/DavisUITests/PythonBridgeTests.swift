import DavisCore
import DavisNumerics
import DavisUI
import Foundation
import Testing

@Suite("PythonBridgeTests")
struct PythonBridgeTests {
    @Test func wrongInterpreterPathGivesNotFound() {
        let info = PythonLocator.locate(settingsPath: "/nonexistent/path/to/python3")
        #expect(info == nil)
    }

    @MainActor
    @Test func pythonBridgeEndToEnd() async throws {
        guard PythonLocator.locate() != nil else {
            // Skipped cleanly when no Python 3.9+ interpreter exists on the machine.
            return
        }

        let project = ProjectModel()
        let d = ReferenceData.D_exp()
        _ = project.perform("Setup") { state in
            let tid = try state.addTable(name: "T", rows: d.x.count, columns: 2)
            state.tables[tid]?.columns[0].name = "x"
            state.tables[tid]?.columns[0].role = .x
            state.tables[tid]?.columns[0].values = .number(d.x)
            state.tables[tid]?.columns[1].name = "y"
            state.tables[tid]?.columns[1].role = .y
            state.tables[tid]?.columns[1].values = .number(d.y)
        }
        project.undoManager = UndoManager()

        let bridge = PythonBridge(project: project)
        defer { bridge.shutdown() }

        // 1. print(1+1) yields output "2"
        let r1 = await bridge.exec("print(1+1)")
        #expect(r1.status == .ok)
        #expect(r1.stdout.trimmingCharacters(in: .whitespacesAndNewlines) == "2")

        // 2. Syntax error returns a traceback
        let r2 = await bridge.exec("def broken(:\n    pass")
        #expect(r2.status == .error)
        #expect(r2.traceback?.contains("SyntaxError") == true)

        // 3. davis.table("T")["x"] returns column; assigning a list creates a column in ONE undo step
        let r3 = await bridge.exec("""
        import davis
        t = davis.table("T")
        xs = t["x"]
        assert len(xs) == \(d.x.count)
        t["y2"] = [float(v) * 2.0 for v in xs]
        print("wrote", len(xs))
        """)
        #expect(r3.status == .ok, Comment(rawValue: r3.traceback ?? ""))
        let tblAfter = project.state.tables.values.first(where: { $0.name == "T" })
        #expect(tblAfter?.columns.contains(where: { $0.name == "y2" }) == true)
        project.undo()
        let tblUndone = project.state.tables.values.first(where: { $0.name == "T" })
        #expect(tblUndone?.columns.contains(where: { $0.name == "y2" }) == false)

        // 4. davis.fit on D_exp returns reference parameters (y0 ~ 0.5, A ~ 8.0, t ~ 2.5)
        let r4 = await bridge.exec("""
        import json
        res = davis.fit(t, x="x", y="y", model="exp_decay")
        print(json.dumps(res["parameters"]))
        """)
        #expect(r4.status == .ok, Comment(rawValue: r4.traceback ?? ""))
        let fitJSON = r4.stdout.trimmingCharacters(in: .whitespacesAndNewlines)
        let fitData = try #require(fitJSON.data(using: .utf8))
        let params = try #require(JSONSerialization.jsonObject(with: fitData) as? [String: Double])
        let expected = Fitting.fit(
            FitProblem(
                x: d.x, y: d.y, model: BuiltinModel.expDecay1.model(),
                initial: InitialGuess.guess(for: .expDecay1, x: d.x, y: d.y)),
            FitOptions(tolerance: 1e-12, maxIterations: 10000, errorScaling: .scaled))
        #expect(abs((params["y0"] ?? 0) - expected.parameters[0]) < 1e-6)
        #expect(abs((params["A"] ?? 0) - expected.parameters[1]) < 1e-6)
        #expect(abs((params["t"] ?? 0) - expected.parameters[2]) < 1e-6)

        // 5. while True: pass stops within 2 s of Stop and the bridge still answers afterwards
        let start = Date()
        let stopTask = Task {
            try? await Task.sleep(nanoseconds: 250_000_000)
            bridge.stop()
        }
        let r5 = await bridge.exec("while True:\n    pass")
        _ = await stopTask.value
        let elapsed = Date().timeIntervalSince(start)
        #expect(r5.status == .interrupted)
        #expect(elapsed < 2.0)

        let r6 = await bridge.exec("print('alive')")
        #expect(r6.status == .ok)
        #expect(r6.stdout.trimmingCharacters(in: .whitespacesAndNewlines) == "alive")
    }
}
