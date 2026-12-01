import Foundation

public enum StudyRoleKind: String, Codable, Equatable {
    case numeric, categorical
}

public struct StudyRoleRequirement: Equatable {
    public var role: StudyRole
    public var label: String
    public var kind: StudyRoleKind
    public var optional: Bool

    public init(role: StudyRole, label: String, kind: StudyRoleKind, optional: Bool = false) {
        self.role = role
        self.label = label
        self.kind = kind
        self.optional = optional
    }
}

public struct StudySettingDescriptor: Equatable {
    public var key: String
    public var label: String
    public var `default`: StudySetting
    public var choices: [String]?

    public init(key: String, label: String, default defaultValue: StudySetting, choices: [String]? = nil) {
        self.key = key
        self.label = label
        self.default = defaultValue
        self.choices = choices
    }
}

public struct StudyMethodDescriptor: Equatable {
    public var id: StudyMethodID
    public var question: StudyQuestion
    public var title: String
    public var roles: [StudyRoleRequirement]
    public var settings: [StudySettingDescriptor]
    public var whyText: String

    public init(
        id: StudyMethodID, question: StudyQuestion, title: String, roles: [StudyRoleRequirement],
        settings: [StudySettingDescriptor] = [], whyText: String = ""
    ) {
        self.id = id
        self.question = question
        self.title = title
        self.roles = roles
        self.settings = settings
        self.whyText = whyText
    }
}

public protocol StudyRunner {
    var methods: [StudyMethodDescriptor] { get }
    func run(_ data: StudyData, method: StudyMethodID, settings: [String: StudySetting]) throws
        -> StudyResult
}

public final class StudyRunnerRegistry {
    public static let shared = StudyRunnerRegistry(runners: builtinStudyRunners)

    private let lock = NSLock()
    private var entries: [StudyMethodID: Entry] = [:]
    private var order: [StudyMethodID] = []

    struct Entry {
        let descriptor: StudyMethodDescriptor
        let runner: any StudyRunner
    }

    public init(runners: [any StudyRunner] = []) {
        for runner in runners { register(runner) }
    }

    public func register(_ runner: any StudyRunner) {
        let methods = runner.methods
        lock.withLock {
            for method in methods {
                if entries[method.id] == nil { order.append(method.id) }
                entries[method.id] = Entry(descriptor: method, runner: runner)
            }
        }
    }

    public func runner(for id: StudyMethodID) -> (any StudyRunner)? {
        entry(for: id)?.runner
    }

    public func methods(for question: StudyQuestion) -> [StudyMethodDescriptor] {
        lock.withLock {
            order.compactMap { entries[$0]?.descriptor }.filter { $0.question == question }
        }
    }

    public func descriptor(for id: StudyMethodID) -> StudyMethodDescriptor? {
        entry(for: id)?.descriptor
    }

    func entry(for id: StudyMethodID) -> Entry? {
        lock.withLock { entries[id] }
    }
}
