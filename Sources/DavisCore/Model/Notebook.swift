import Foundation

public struct Notebook: Codable, Equatable {
    public var title = ""
    public var blocks: [NotebookBlock] = []

    public init() {}
}

public struct NotebookBlock: Codable, Equatable, Identifiable {
    public enum Source: Codable, Equatable, Hashable {
        case result(UUID)
        case figure(UUID)
    }

    public enum Snapshot: Codable, Equatable {
        case result(summary: String, markdown: String)
        case figure(png: Data)
    }

    public enum Content: Codable, Equatable {
        case prose(String)
        case linked(Source)
        case frozen(Source, Snapshot)
    }

    public let id: UUID
    public var title: String
    public var content: Content

    public init(id: UUID = UUID(), title: String, content: Content) {
        self.id = id
        self.title = title
        self.content = content
    }
}

public enum NotebookLinkStatus: Equatable {
    case live, paused, frozen, stale(String), unavailable(String)

    public var label: String {
        switch self {
        case .live: return "Live"
        case .paused: return "Paused"
        case .frozen: return "Frozen"
        case .stale(let reason): return "Stale · \(reason)"
        case .unavailable(let reason): return "Unavailable · \(reason)"
        }
    }

    public var canCapture: Bool {
        switch self {
        case .live, .paused, .frozen: return true
        case .stale, .unavailable: return false
        }
    }
}

extension ProjectState {
    public var notebookNode: NodeRef { .notebook(rootFolder) }

    public func notebookFitCounts(_ card: ResultCard) -> (used: Int, excluded: Int)? {
        let settings = card.result.provenance?.settings ?? card.derivation.flatMap { derivations[$0]?.spec }
        guard notebookStatus(for: .result(card.id)).canCapture, case .fit(let spec) = settings,
            let id = card.derivation, let derivation = derivations[id],
            analysisState(of: id) != .frozen, let table = tables[spec.input.table],
            let input = try? DerivationEngine.resolve(self, spec.input, names: derivation.inputNames)
        else { return nil }
        return (input.x.count, table.rowCount - input.x.count)
    }

    public func notebookTitle(for source: NotebookBlock.Source) -> String? {
        switch source {
        case .result(let id): return results.first { $0.id == id }?.title
        case .figure(let id): return figures[id]?.name
        }
    }

    public func notebookStatus(for source: NotebookBlock.Source) -> NotebookLinkStatus {
        switch source {
        case .result(let id):
            guard let card = results.first(where: { $0.id == id }) else {
                return .unavailable("The result was removed.")
            }
            guard let derivation = card.derivation else { return .frozen }
            return notebookAnalysisStatus(derivation)
        case .figure(let id):
            guard let figure = figures[id] else { return .unavailable("The figure was removed.") }
            func tableStatus(_ id: UUID, columns: [UUID]) -> NotebookLinkStatus {
                if let source = figure.diagnosticSource, id == source.tableID {
                    let inputStatus: NotebookLinkStatus
                    switch source.request {
                    case .groupedBox(let table, let response, let group, _):
                        inputStatus = tableStatus(table, columns: [response, group])
                    case .normalQQ(let table, let response, _):
                        inputStatus = tableStatus(table, columns: [response])
                    case .residuals(let fit):
                        inputStatus = notebookAnalysisStatus(fit)
                    }
                    guard inputStatus.canCapture else { return inputStatus }
                    do {
                        let resolved = try source.table(for: source.request.resolve(in: self))
                        guard columns.allSatisfy({ id in resolved.columns.contains { $0.id == id } }) else {
                            return .unavailable("A diagnostic plot column is unavailable.")
                        }
                        return inputStatus
                    } catch {
                        return .unavailable(error.localizedDescription)
                    }
                }
                guard let table = tables[id], columns.allSatisfy({ id in
                    table.columns.contains { $0.id == id }
                }) else { return .unavailable("A plotted table or column was removed.") }
                let producers = derivations.values.filter { d in
                    d.output.tableID == id || columns.contains(where: d.output.columns.contains)
                }.sorted { $0.id.uuidString < $1.id.uuidString }
                return figureStatus(producers.map { notebookAnalysisStatus($0.id) })
            }
            func matrixStatus(_ id: UUID) -> NotebookLinkStatus {
                guard matrices[id] != nil else { return .unavailable("A plotted matrix was removed.") }
                return figureStatus(derivations.values.filter { $0.output.matrix == id }
                    .map { notebookAnalysisStatus($0.id) })
            }
            if let plot = figure.plot3D {
                switch plot.source {
                case .matrix(let id): return matrixStatus(id)
                case .columns(let id, let x, let y, let z, _): return tableStatus(id, columns: [x, y, z])
                case .function: return .live
                }
            }
            var statuses: [NotebookLinkStatus] = []
            for series in figure.layers.flatMap(\.series) where series.visible {
                let status: NotebookLinkStatus
                switch series.source {
                case .columns(let id, let x, let y, let xe, let ye, let extra):
                    status = tableStatus(id, columns: [x, y, xe, ye].compactMap { $0 } + extra)
                case .matrix(let id): status = matrixStatus(id)
                case .function: status = .live
                }
                statuses.append(status)
            }
            return figureStatus(statuses)
        }
    }

    private func figureStatus(_ sources: [NotebookLinkStatus]) -> NotebookLinkStatus {
        if let invalid = sources.first(where: { !$0.canCapture }) { return invalid }
        return sources.contains(.paused) ? .paused : .live
    }

    private func notebookAnalysisStatus(_ id: UUID, visiting: Set<UUID> = []) -> NotebookLinkStatus {
        guard !visiting.contains(id) else { return .stale("The source analyses refer to each other.") }
        switch analysisState(of: id) {
        case .live, .paused:
            guard let d = derivations[id] else { return .unavailable("The analysis was removed.") }
            if DerivationEngine.inputsChanged(d, in: self) {
                return .stale("Refresh the analysis.")
            }
            let inputs = DerivationEngine.requiredInputs(of: d, in: self)
            let upstream = derivations.values.filter { producer in
                producer.id != id && (!inputs.isDisjoint(with: producer.output.columns)
                    || producer.output.matrix.map(inputs.contains) == true)
            }.sorted { $0.id.uuidString < $1.id.uuidString }
            for producer in upstream {
                if !notebookAnalysisStatus(producer.id, visiting: visiting.union([id])).canCapture {
                    return .stale("Refresh or restore the upstream analysis “\(producer.name)”.")
                }
            }
            return d.live ? .live : .paused
        case .frozen: return .frozen
        case .stale: return .stale("Inputs changed while the analysis was paused.")
        case .failed(let message, _): return .stale(message)
        case nil: return .unavailable("The analysis was removed.")
        }
    }
}
