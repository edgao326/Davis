import DavisFormula
import Foundation

/// Brings live derivations up to date after each `ProjectSession.perform`
/// (architecture §6): staleness from `inputRevisions`, producers before
/// consumers, cycle members fail with one message, a failure keeps the previous
/// output values.
public enum DerivationEngine {
    static let cycleMessage = "These formulas refer to each other."
    /// The recorded revision of an input that no longer exists.
    static let missingRevision: UInt64 = .max

    public static func update(_ state: inout ProjectState) {
        var passes = 0
        let bound = state.derivations.count + 2
        while passes < bound {
            passes += 1
            let graph = dependencies(in: state)
            let cycleMembers = membersOfCycles(graph: graph)
            for id in cycleMembers {
                fail(&state, id, message: cycleMessage)
            }
            let stale = state.derivations.keys.filter { isStale(state, $0) }
            let run = orderedRun(stale: Set(stale), graph: graph, excluding: cycleMembers)
            guard !run.isEmpty else { return }
            for id in run {
                runDerivation(state: &state, id: id)
            }
        }
    }

    // MARK: - Dependencies

    /// producer → consumers edges between derivations. A derivation consumes a
    /// column another derivation outputs.
    static func dependencies(in state: ProjectState) -> [UUID: Set<UUID>] {
        var producerOf: [UUID: UUID] = [:]  // output column/matrix id → derivation id
        for d in state.derivations.values where d.live && !d.frozen {
            for columnID in d.output.columns { producerOf[columnID] = d.id }
            if let matrix = d.output.matrix { producerOf[matrix] = d.id }
        }
        var graph: [UUID: Set<UUID>] = [:]
        for d in state.derivations.values where d.live && !d.frozen {
            for (inputID, _) in inputColumns(of: d, in: state) {
                if let producer = producerOf[inputID], producer != d.id {
                    graph[producer, default: []].insert(d.id)
                }
            }
        }
        return graph
    }

    /// Derivation ids that sit on a dependency cycle.
    static func membersOfCycles(graph: [UUID: Set<UUID>]) -> Set<UUID> {
        var members = Set<UUID>()
        for start in graph.keys where reaches(graph: graph, from: start, to: start) {
            members.insert(start)
        }
        return members
    }

    private static func reaches(graph: [UUID: Set<UUID>], from start: UUID, to target: UUID) -> Bool {
        var seen = Set<UUID>()
        var stack = Array(graph[start] ?? [])
        while let node = stack.popLast() {
            if node == target { return true }
            guard seen.insert(node).inserted else { continue }
            stack.append(contentsOf: graph[node] ?? [])
        }
        return false
    }

    // MARK: - Staleness and ordering

    /// Recorded input revisions vs the current ones; a column that vanished
    /// counts as `missingRevision` (recorded once, then the derivation stays
    /// failed but quiet until another input changes).
    static func isStale(_ state: ProjectState, _ id: UUID) -> Bool {
        guard let d = state.derivations[id], d.live, !d.frozen else { return false }
        if d.status == .failed(cycleMessage) { return true }
        return inputsChanged(d, in: state)
    }

    static func inputsChanged(_ d: Derivation, in state: ProjectState) -> Bool {
        guard d.hasRun else { return true }
        let required = requiredInputs(of: d, in: state)
        for inputID in required.union(d.inputRevisions.keys) {
            let current = required.contains(inputID)
                ? revision(of: inputID, in: state) ?? missingRevision : missingRevision
            let recorded = d.inputRevisions[inputID] ?? missingRevision
            if current != recorded { return true }
        }
        return false
    }

    /// Every input id a spec references, whether it still resolves or not.
    static func requiredInputs(of d: Derivation, in state: ProjectState) -> Set<UUID> {
        var ids = Set(inputColumns(of: d, in: state).map { $0.0 })
        func maybe(_ id: UUID?) {
            if let id { ids.insert(id) }
        }
        switch d.spec {
        case .fit(let s):
            maybe(s.input.x)
            maybe(s.input.y)
            maybe(s.input.yError)
            if case .column(let id) = s.weighting { maybe(id) }
        case .statistics(let s):
            for id in s.columns { maybe(id) }
        case .fft(let s):
            maybe(s.real)
            maybe(s.imaginary)
            maybe(s.x)
        case .fftFilter(let s):
            maybe(s.input.x)
            maybe(s.input.y)
            maybe(s.input.yError)
        case .smooth(let s):
            maybe(s.input.x)
            maybe(s.input.y)
            maybe(s.input.yError)
        case .interpolate(let s):
            maybe(s.input.x)
            maybe(s.input.y)
            maybe(s.input.yError)
        case .integrate(let s):
            maybe(s.input.x)
            maybe(s.input.y)
            maybe(s.input.yError)
        case .differentiate(let s):
            maybe(s.input.x)
            maybe(s.input.y)
            maybe(s.input.yError)
        case .correlate(let s):
            maybe(s.x)
            maybe(s.y)
        case .convolve(let s):
            maybe(s.signal)
            maybe(s.response)
        case .frequencyCount(let s):
            maybe(s.column)
        case .study(let s):
            for id in studyRoleIDs(s) { maybe(id) }
        case .columnFormula, .matrixFormula:
            break  // references resolve by name; found inputs already in `ids`
        }
        return ids
    }

    static func revision(of id: UUID, in state: ProjectState) -> UInt64? {
        if let m = state.matrices[id] { return m.revision }
        for table in state.tables.values {
            if let column = table.columns.first(where: { $0.id == id }) {
                return column.revision
            }
        }
        return nil
    }

    /// Stale derivations plus their downstream consumers, producers first.
    static func orderedRun(
        stale: Set<UUID>, graph: [UUID: Set<UUID>],
        excluding cycles: Set<UUID>
    ) -> [UUID] {
        var included = stale.subtracting(cycles)
        var stack = Array(included)
        while let node = stack.popLast() {
            for consumer in graph[node] ?? [] where !cycles.contains(consumer) {
                if included.insert(consumer).inserted { stack.append(consumer) }
            }
        }
        // Kahn's algorithm restricted to `included`, edges producer → consumer.
        var indegree: [UUID: Int] = [:]
        var localEdges: [UUID: [UUID]] = [:]
        for node in included { indegree[node] = 0 }
        for (producer, consumers) in graph {
            for consumer in consumers where included.contains(producer) && included.contains(consumer) {
                localEdges[producer, default: []].append(consumer)
                indegree[consumer] = (indegree[consumer] ?? 0) + 1
            }
        }
        var queue = included.filter { (indegree[$0] ?? 0) == 0 }.sorted { $0.uuidString < $1.uuidString }
        var order: [UUID] = []
        while let node = queue.popLast() {
            order.append(node)
            for consumer in localEdges[node] ?? [] {
                indegree[consumer] = (indegree[consumer] ?? 1) - 1
                if indegree[consumer] == 0 { queue.append(consumer) }
            }
        }
        return order
    }

    // MARK: - Input columns

    /// Resolves the columns a spec reads to `(id, name)` pairs. A formula
    /// column resolves `col("x")` / `tablecol("T","x")` references by name.
    static func inputColumns(of d: Derivation, in state: ProjectState) -> [(UUID, String)] {
        var result: [(UUID, String)] = []
        func column(_ id: UUID?, in table: UUID) {
            guard let id,
                let column = state.tables[table]?.columns.first(where: { $0.id == id })
            else { return }
            result.append((id, column.name))
        }
        func rangeColumns(_ r: DataRange) {
            column(r.x, in: r.table)
            column(r.y, in: r.table)
            column(r.yError, in: r.table)
        }
        switch d.spec {
        case .columnFormula(let s):
            if let formula = try? Formula(s.expression) {
                for ref in formula.references {
                    switch ref {
                    case .column(let name):
                        if let c = state.tables[s.table]?.columns.first(where: { $0.name == name }) {
                            result.append((c.id, name))
                        }
                    case .tableColumn(let table, let col):
                        if let t = state.tables.values.first(where: { $0.name == table }),
                            let c = t.columns.first(where: { $0.name == col })
                        {
                            result.append((c.id, col))
                        }
                    }
                }
            }
        case .matrixFormula(let s):
            if let m = state.matrices[s.matrix] { result.append((s.matrix, m.name)) }
        case .fit(let s):
            rangeColumns(s.input)
            if case .column(let id) = s.weighting { column(id, in: s.input.table) }
        case .statistics(let s):
            for id in s.columns { column(id, in: s.table) }
        case .fft(let s):
            column(s.real, in: s.table)
            column(s.imaginary, in: s.table)
            column(s.x, in: s.table)
        case .fftFilter(let s): rangeColumns(s.input)
        case .smooth(let s): rangeColumns(s.input)
        case .interpolate(let s): rangeColumns(s.input)
        case .integrate(let s): rangeColumns(s.input)
        case .differentiate(let s): rangeColumns(s.input)
        case .correlate(let s):
            column(s.x, in: s.table)
            column(s.y, in: s.table)
        case .convolve(let s):
            column(s.signal, in: s.table)
            column(s.response, in: s.table)
        case .frequencyCount(let s):
            column(s.column, in: s.table)
        case .study(let s):
            for id in studyRoleIDs(s) { column(id, in: s.input.table) }
        }
        return result
    }

    // MARK: - Running

    private static func runDerivation(state: inout ProjectState, id: UUID) {
        guard var d = state.derivations[id], d.live, !d.frozen else { return }
        var snapshot: [UUID: ResultProvenance.Input] = [:]
        for (inputID, name) in inputColumns(of: d, in: state) {
            snapshot[inputID] = ResultProvenance.Input(name: name, revision: revision(of: inputID, in: state) ?? 0)
        }
        let previousResult = d.result
        do {
            let spec = try evaluate(&state, &d)
            d.status = .ok
            d.runRevision += 1
            let provenance = ResultProvenance(
                derivation: id, method: spec.provenanceMethod, inputs: snapshot, settings: spec,
                rowScope: spec.provenanceScope, runRevision: d.runRevision)
            d.provenance = provenance
            d.result?.provenance = provenance
            d.result?.lastComputedAt = Date(timeIntervalSince1970: Date().timeIntervalSince1970.rounded(.down))
            recordCard(for: d, in: &state)
        } catch let error as EditError {
            d.status = .failed(error.message)
            d.result = previousResult
        } catch {
            d.status = .failed(error.localizedDescription)
            d.result = previousResult
        }
        recordInputs(for: &d, in: state)
        state.derivations[id] = d
    }

    private static func fail(_ state: inout ProjectState, _ id: UUID, message: String) {
        guard var d = state.derivations[id], d.live, !d.frozen else { return }
        recordInputs(for: &d, in: state)
        d.status = .failed(message)
        state.derivations[id] = d
    }

    private static func recordInputs(for d: inout Derivation, in state: ProjectState) {
        d.inputRevisions = [:]
        let inputs = inputColumns(of: d, in: state)
        for (inputID, name) in inputs {
            d.inputRevisions[inputID] = revision(of: inputID, in: state) ?? missingRevision
            d.inputNames[inputID] = name
        }
        for id in requiredInputs(of: d, in: state) where d.inputRevisions[id] == nil {
            d.inputRevisions[id] = missingRevision
        }
        d.hasRun = true
    }

    /// Adds or replaces the derivation's result card.
    private static func recordCard(for d: Derivation, in state: inout ProjectState) {
        guard let result = d.result else { return }
        if let index = state.results.firstIndex(where: { $0.derivation == d.id }) {
            state.results[index].title = result.title
            state.results[index].result = result
        } else {
            state.results.append(ResultCard(
                derivation: d.id, title: result.title, result: result, createdAt: Date()))
        }
    }

    private static func studyRoleIDs(_ spec: StudySpec) -> [UUID] {
        guard let descriptor = StudyRunnerRegistry.shared.descriptor(for: spec.method) else {
            return spec.input.roles.sorted { $0.key.rawValue < $1.key.rawValue }.map(\.value)
        }
        return descriptor.roles.compactMap { spec.input.roles[$0.role] }
    }
}
