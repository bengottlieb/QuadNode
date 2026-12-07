import Foundation
import Testing
import QuadModels
@testable import QuadSessions

struct SessionTaskListTests {
	typealias List = SessionTaskList
	static let plan = List.planTool

	static func json(_ object: Any) throws -> JSONValue {
		try JSONDecoder().decode(JSONValue.self, from: JSONSerialization.data(withJSONObject: object))
	}

	static func fold(_ calls: [(String, Any)]) throws -> List? {
		try calls.reduce(nil) { list, call in List.updating(list, toolName: call.0, input: try json(call.1)) }
	}

	static func statuses(_ list: List?) -> [List.Status]? { list?.items.map(\.status) }

	static var three: [String: Any] { ["items": [["content": "One", "status": "in_progress"], ["content": "Two", "status": "pending"], ["content": "Three", "status": "pending"]], "scope": "turn"] }

	@Test func itemsReplaceTheList() throws {
		let list = try Self.fold([(Self.plan, ["items": [["content": "Old", "status": "completed"]]]), (Self.plan, Self.three)])
		#expect(list?.items.map(\.content) == ["One", "Two", "Three"])
		#expect(Self.statuses(list) == [.inProgress, .pending, .pending])
		#expect(list?.completedCount == 0)
	}

	@Test func advanceCompletesTheCurrentStepAndStartsTheNext() throws {
		let list = try Self.fold([(Self.plan, Self.three), (Self.plan, ["advance": true])])
		#expect(Self.statuses(list) == [.completed, .inProgress, .pending])
		#expect(list?.completedCount == 1)
	}

	@Test func advanceWithNothingPendingAndPastTheEnd() throws {
		let advance: (String, Any) = (Self.plan, ["advance": true])
		let last = try Self.fold([(Self.plan, Self.three), advance, advance])
		#expect(Self.statuses(last) == [.completed, .completed, .inProgress])
		let finished = try Self.fold([(Self.plan, Self.three), advance, advance, advance])
		#expect(Self.statuses(finished) == [.completed, .completed, .completed])
		let beyond = try Self.fold([(Self.plan, Self.three), advance, advance, advance, advance])
		#expect(Self.statuses(beyond) == [.completed, .completed, .completed])
	}

	@Test func doneAndStartUseOneBasedIndexes() throws {
		let list = try Self.fold([(Self.plan, Self.three), (Self.plan, ["done": [1, 2], "start": 3])])
		#expect(Self.statuses(list) == [.completed, .completed, .inProgress])
		let onlyStart = try Self.fold([(Self.plan, Self.three), (Self.plan, ["start": 2])])
		#expect(Self.statuses(onlyStart) == [.inProgress, .inProgress, .pending])
		let onlyDone = try Self.fold([(Self.plan, Self.three), (Self.plan, ["done": [1]])])
		#expect(Self.statuses(onlyDone) == [.completed, .pending, .pending])
	}

	@Test func todoWriteReplacesTheList() throws {
		let todos: [String: Any] = ["todos": [["content": "Read", "status": "completed", "activeForm": "Reading"], ["content": "Write", "status": "in_progress", "activeForm": "Writing"]]]
		let list = try Self.fold([(Self.plan, Self.three), (List.todoTool, todos)])
		#expect(list?.items.map(\.content) == ["Read", "Write"])
		#expect(Self.statuses(list) == [.completed, .inProgress])
	}

	@Test func updatesWithoutAListAreDropped() throws {
		#expect(try Self.fold([(Self.plan, ["advance": true]), (Self.plan, ["done": [1], "start": 2])]) == nil)
		let later = try Self.fold([(Self.plan, ["advance": true]), (Self.plan, Self.three)])
		#expect(Self.statuses(later) == [.inProgress, .pending, .pending])
	}

	@Test func otherToolsAndBadShapesAreIgnored() throws {
		let base = try Self.fold([(Self.plan, Self.three)])
		let calls: [(String, Any)] = [
			("Bash", ["command": "ls", "items": [["content": "x"]]]),
			("TaskCreate", ["todos": [["content": "x"]]]),
			(Self.plan, ["done": [0, 4, -1, 1.5, "2", NSNull()], "start": 99]),
			(Self.plan, ["start": "1"]),
			(Self.plan, ["advance": false]),
			(Self.plan, ["items": "not a list"]),
			(Self.plan, ["unexpected": true]),
			(Self.plan, [1, 2, 3]),
		]
		#expect(try Self.fold([(Self.plan, Self.three)] + calls) == base)
	}

	@Test func badItemsAreSkippedAndUnknownStatusesArePending() throws {
		let items: [Any] = [["content": "Kept", "status": "blocked"], ["content": "", "status": "pending"], ["status": "pending"], "text", ["content": 3], ["content": "No status"], ["content": "Done", "status": "completed"]]
		let list = try Self.fold([(Self.plan, ["items": items])])
		#expect(list?.items.map(\.content) == ["Kept", "No status", "Done"])
		#expect(Self.statuses(list) == [.pending, .pending, .completed])
		#expect(try Self.fold([(Self.plan, ["items": []])])?.items.isEmpty == true)
	}

	@Test func theTranscriptFoldKeepsTheListAcrossTurns() throws {
		typealias L = StatusLines
		let lines = [L.prompt("Go", at: 0), L.toolUse("toolu_1", Self.plan, Self.three, at: 1), L.toolResult("toolu_1", at: 1.1), L.toolUse("toolu_2", Self.plan, ["advance": true], at: 2), L.system("stop_hook_summary", at: 3), L.prompt("Next", at: 4)]
		let activity = try L.fold(lines)
		#expect(Self.statuses(activity.taskList) == [.completed, .inProgress, .pending])
		let status = SessionStatusRules.detail(SessionStatusInput(summary: SessionSummary(id: "s", fileURL: URL(filePath: "/dev/null"), modified: L.start), transcript: activity))
		#expect(status.taskList == activity.taskList)
	}
}
