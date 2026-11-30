import Foundation
import SwiftUI

/// The one table of commands. Menus, toolbar, context menus and the palette
/// are all generated from it (architecture §12).
public final class CommandRegistry {
    /// The app-wide registry, built once.
    public static let standard: CommandRegistry = {
        let registry = CommandRegistry()
        CommandDefinitions.registerAll(into: registry)
        return registry
    }()

    public private(set) var commands: [AppCommand] = []
    private var byID: [String: AppCommand] = [:]

    public init() {}

    public func register(_ command: AppCommand) {
        precondition(byID[command.id] == nil, "duplicate command id \(command.id)")
        commands.append(command)
        byID[command.id] = command
    }

    public func command(_ id: String) -> AppCommand? { byID[id] }

    /// Commands of one top-level menu in registration order, section-grouped.
    public func menuItems(_ menu: String) -> [AppCommand] {
        commands.filter { $0.topMenu == menu && !$0.unlisted }
    }

    /// Runs `id` when enabled; returns whether it ran.
    @discardableResult
    public static func run(
        _ id: String, registry: CommandRegistry,
        context: CommandContext
    ) -> Bool {
        guard let command = registry.command(id),
            command.isEnabled(context).isEnabled
        else { return false }
        command.run(context)
        return true
    }
}

/// Convenience alias used by views that hold a context.
public enum CommandRunner {
    private static var contexts: [(owner: ObjectIdentifier, makeContext: () -> CommandContext)] = []

    static func registerContext(for document: DavisDocument, makeContext: @escaping () -> CommandContext) {
        unregisterContext(for: document)
        contexts.append((ObjectIdentifier(document), makeContext))
    }

    static func unregisterContext(for document: DavisDocument) {
        let owner = ObjectIdentifier(document)
        contexts.removeAll { $0.owner == owner }
    }

    public static func contextProvider() -> CommandContext? {
        contexts.last?.makeContext()
    }

    @discardableResult
    public static func run(_ id: String) -> Bool {
        guard let context = contextProvider() else { return false }
        return CommandRegistry.run(id, registry: CommandRegistry.standard, context: context)
    }
}
