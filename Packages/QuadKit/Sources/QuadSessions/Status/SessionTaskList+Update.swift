import Foundation
import QuadModels

public extension SessionTaskList {
	/// Folds one tool call into `list`: a call that replaces it (`init(toolName:input:)`) wins; a plan update applies to the
	/// current list and is dropped when there is none yet (a list it can't see is never guessed). Other calls change nothing.
	static func updating(_ list: SessionTaskList?, toolName: String, input: JSONValue) -> SessionTaskList? {
		if let replaced = SessionTaskList(toolName: toolName, input: input) { return replaced }
		guard toolName == planTool, var list else { return list }
		list.applyUpdate(input)
		return list
	}

	/// The plan tool's updates: `advance: true` completes the step in progress and starts the next pending one;
	/// `done` (1-based indexes) completes those steps and `start` (1-based) starts one. Out-of-range or malformed
	/// indexes are ignored.
	mutating func applyUpdate(_ input: JSONValue) {
		if input["advance"]?.boolValue == true {
			advance()
			return
		}
		let done = input["done"].map { $0.arrayValue ?? [$0] } ?? []
		for index in done.compactMap(Self.position) { setStatus(.completed, at: index) }
		if let start = input["start"].flatMap(Self.position) { setStatus(.inProgress, at: start) }
	}

	private mutating func advance() {
		for index in items.indices where items[index].status == .inProgress { items[index].status = .completed }
		if let next = items.firstIndex(where: { $0.status == .pending }) { items[next].status = .inProgress }
	}

	private mutating func setStatus(_ status: Status, at position: Int) {
		guard items.indices.contains(position - 1) else { return }
		items[position - 1].status = status
	}

	/// A whole-number 1-based position.
	private static func position(_ value: JSONValue) -> Int? {
		guard let number = value.doubleValue, number == number.rounded(), abs(number) < 1e9 else { return nil }
		return Int(number)
	}
}
