import Foundation
import QuadModels

/// The agent's task list (its plan: steps that are pending, in progress or completed), from the newest call that
/// replaces it with the later step updates applied. Persists across turns until replaced. docs/protocol.md,
/// "Session status signals".
public struct SessionTaskList: Sendable, Hashable {
	public enum Status: String, Sendable, Hashable {
		case pending
		case inProgress = "in_progress"
		case completed

		public var displayName: String {
			switch self {
			case .pending: "Pending"
			case .inProgress: "In progress"
			case .completed: "Completed"
			}
		}
	}

	public struct Item: Sendable, Hashable {
		public var content: String
		public var status: Status

		public init(content: String, status: Status) {
			self.content = content
			self.status = status
		}
	}

	/// The desktop app's tool: `items` replaces the list; `advance` and `done`/`start` update it.
	public static let planTool = "mcp__ccd_turn__update_plan"
	/// The CLI's own tool: `todos` replaces the list.
	public static let todoTool = "TodoWrite"

	public var items: [Item]

	public init(items: [Item]) {
		self.items = items
	}

	/// The list a call replaces the current one with: `TodoWrite`'s `todos`, or the plan tool's `items`. Nil for any other
	/// call (including the plan tool's updates). Entries without text are skipped; an unknown or missing status is pending.
	public init?(toolName: String, input: JSONValue) {
		let key = switch toolName {
		case Self.planTool: "items"
		case Self.todoTool: "todos"
		default: ""
		}
		guard !key.isEmpty, let entries = input[key]?.arrayValue else { return nil }
		items = entries.compactMap { entry in
			guard let content = entry["content"]?.stringValue, !content.isEmpty else { return nil }
			return Item(content: content, status: entry["status"]?.stringValue.flatMap(Status.init(rawValue:)) ?? .pending)
		}
	}

	public var completedCount: Int { items.filter { $0.status == .completed }.count }
}
