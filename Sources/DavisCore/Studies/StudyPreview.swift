import Foundation

public struct StudyIssue: Equatable {
    public var message: String
    public var remedy: String

    public init(message: String, remedy: String) {
        self.message = message
        self.remedy = remedy
    }
}

public struct StudyPreflight: Equatable {
    public var counts: StudyCounts
    public var issues: [StudyIssue]
    public var warnings: [StudyWarning]
}

public struct StudyPreview: Equatable {
    public var preflight: StudyPreflight
    public var result: StudyResult?
    public var error: String?
}

extension ProjectState {
    public func previewStudy(_ spec: StudySpec, names: [UUID: String] = [:]) -> StudyPreview {
        evaluateStudy(spec, names: names).preview
    }

    public func studyGroupChoices(_ spec: StudySpec) -> [String] {
        guard let table = tables[spec.input.table],
              let method = StudyRunnerRegistry.shared.descriptor(for: spec.method),
              method.question == spec.question
        else { return [] }
        let (columns, issues) = studyColumns(table, spec.input, method, [:])
        guard issues.isEmpty else { return [] }
        return resolveStudyRows(table.rowCount, scope: spec.input.scope, columns: columns).groupOrder
    }

    func evaluateStudy(_ spec: StudySpec, names: [UUID: String]) -> (preview: StudyPreview, spec: StudySpec) {
        var preview = StudyPreview(
            preflight: StudyPreflight(
                counts: StudyCounts(total: tables[spec.input.table]?.rowCount ?? 0, used: 0),
                issues: [], warnings: []))
        guard let entry = StudyRunnerRegistry.shared.entry(for: spec.method),
            entry.descriptor.question == spec.question
        else {
            preview.preflight.issues = [
                StudyIssue(message: "This analysis method is unavailable.", remedy: "Choose another method.")
            ]
            return (preview, spec)
        }
        guard let table = tables[spec.input.table] else {
            preview.preflight.issues = [
                StudyIssue(message: "The input table no longer exists.", remedy: "Select a table.")
            ]
            return (preview, spec)
        }
        let (columns, issues) = studyColumns(table, spec.input, entry.descriptor, names)
        preview.preflight.issues = issues
        guard issues.isEmpty else { return (preview, spec) }
        let data = resolveStudyRows(table.rowCount, scope: spec.input.scope, columns: columns)
        preview.preflight.counts = data.counts
        guard data.counts.used > 0 else {
            preview.preflight.issues = [
                StudyIssue(message: "No usable rows remain.", remedy: "Check the row scope, masks and input values.")
            ]
            return (preview, spec)
        }

        var effective = spec
        for setting in entry.descriptor.settings where effective.settings[setting.key] == nil {
            effective.settings[setting.key] = setting.default
        }
        do {
            var result = try entry.runner.run(data, method: spec.method, settings: effective.settings)
            result.counts = data.counts
            preview.preflight.warnings = result.warnings
            preview.preflight.issues = result.warnings.filter(\.blocking).map {
                StudyIssue(message: $0.message, remedy: "Review the selected inputs and method settings.")
            }
            if preview.preflight.issues.isEmpty { preview.result = result }
        } catch let error as EditError {
            preview.error = error.message
        } catch {
            preview.error = error.localizedDescription
        }
        return (preview, effective)
    }
}

private struct StudyColumn {
    var requirement: StudyRoleRequirement
    var column: Column

    func number(at row: Int) -> Double? {
        switch column.values {
        case .number(let values), .date(let values):
            guard values.indices.contains(row), values[row].isFinite else { return nil }
            return values[row]
        case .text:
            return nil
        }
    }

    func label(at row: Int) -> String? {
        switch column.values {
        case .number, .date:
            return number(at: row).map { $0 == 0 ? "0.0" : String($0) }
        case .text(let values):
            guard values.indices.contains(row), !values[row].isEmpty else { return nil }
            return values[row]
        }
    }

    func isMissing(at row: Int) -> Bool {
        switch requirement.kind {
        case .numeric: return number(at: row) == nil
        case .categorical: return label(at: row) == nil
        }
    }
}

private func studyColumns(
    _ table: Table, _ input: StudyInput, _ method: StudyMethodDescriptor, _ names: [UUID: String]
) -> ([StudyColumn], [StudyIssue]) {
    var columns: [StudyColumn] = []
    var issues: [StudyIssue] = []
    for requirement in method.roles {
        let remedy = "Select a \(requirement.kind.rawValue) column for \(requirement.label)."
        guard let id = input.roles[requirement.role] else {
            if !requirement.optional {
                issues.append(StudyIssue(message: "\(requirement.label) is required.", remedy: remedy))
            }
            continue
        }
        guard let column = table.columns.first(where: { $0.id == id }) else {
            issues.append(StudyIssue(message: "Column '\(names[id] ?? "?")' no longer exists.", remedy: remedy))
            continue
        }
        if requirement.kind == .numeric, case .text = column.values {
            issues.append(StudyIssue(message: "Column '\(column.name)' is not numeric.", remedy: remedy))
        } else {
            columns.append(StudyColumn(requirement: requirement, column: column))
        }
    }
    return (columns, issues)
}

private func resolveStudyRows(_ total: Int, scope: RowScope, columns: [StudyColumn]) -> StudyData {
    var data = StudyData(rows: [], counts: StudyCounts(total: total, used: 0))
    for column in columns {
        let role = column.requirement.role
        switch column.requirement.kind {
        case .numeric:
            data.numeric[role] = []
            if !column.column.unit.isEmpty { data.units[role] = column.column.unit }
        case .categorical: data.categorical[role] = []
        }
    }
    let x = columns.first { $0.requirement.role == .x }
    var seenGroups: Set<String> = []
    for row in 0..<total {
        let xValue = x == nil ? Double(row + 1) : x?.number(at: row)
        let below = xValue.map { value in scope.xMin.map { value < $0 } ?? false } ?? false
        let above = xValue.map { value in scope.xMax.map { value > $0 } ?? false } ?? false
        if scope.rows?.contains(row) == false || scope.selection?.contains(row) == false || below || above {
            data.counts.excluded[.outOfScope, default: 0] += 1
        } else if columns.contains(where: { $0.column.masked.contains(row) }) {
            data.counts.excluded[.masked, default: 0] += 1
        } else if columns.contains(where: { $0.isMissing(at: row) }) {
            data.counts.excluded[.missing, default: 0] += 1
        } else {
            data.rows.append(row)
            for column in columns {
                let role = column.requirement.role
                switch column.requirement.kind {
                case .numeric:
                    if let value = column.number(at: row) { data.numeric[role]?.append(value) }
                case .categorical:
                    if let label = column.label(at: row) {
                        data.categorical[role]?.append(label)
                        if role == .group, seenGroups.insert(label).inserted {
                            data.groupOrder.append(label)
                        }
                    }
                }
            }
        }
    }
    data.counts.used = data.rows.count
    return data
}
