import Foundation

public enum AnalysisState: Equatable {
    case live, paused, stale
    case failed(message: String, hasPreviousValues: Bool)
    case frozen

    public var label: String {
        switch self {
        case .live: return "Live · up to date"
        case .paused: return "Paused"
        case .stale: return "Paused · inputs changed"
        case .failed(_, let hasPreviousValues):
            return hasPreviousValues ? "Failed · showing previous values" : "Failed"
        case .frozen: return "Frozen"
        }
    }
}

extension ProjectState {
    public mutating func setLive(_ id: UUID, _ live: Bool) throws {
        guard var derivation = derivations[id] else {
            throw EditError("That analysis does not exist.")
        }
        guard !live || !derivation.frozen else {
            throw EditError("A frozen analysis cannot be resumed.")
        }
        guard derivation.live != live else { return }
        derivation.live = live
        if live { derivation.hasRun = false }
        derivations[id] = derivation
    }

    public func analysisState(of id: UUID) -> AnalysisState? {
        guard let derivation = derivations[id] else { return nil }
        if derivation.frozen { return .frozen }
        if !derivation.live, derivation.hasRun || derivation.result != nil || derivation.provenance != nil,
            DerivationEngine.inputsChanged(derivation, in: self)
        {
            return .stale
        }
        if case .failed(let message) = derivation.status {
            return .failed(
                message: message, hasPreviousValues: derivation.runRevision > 0 || derivation.result != nil)
        }
        return derivation.live ? .live : .paused
    }
}
