import Foundation
import Testing
import QuadModels

/// The desktop app's turn-ending box is a `wrap_up` tool call; its recap, question and choices are what the user saw.
struct WrapUpTests {
	static let input = JSONValue.object([
		"recap": .string("  Deleted the worktree.\n"),
		"ask": .string("Delete the build folders too?"),
		"actions": .array([.object(["label": .string("Delete them")]), .object(["label": .string(" ")]), .object(["label": .string("Keep them")])]),
	])

	@Test func readsRecapQuestionAndChoicesTrimmed() throws {
		let wrapUp = try #require(WrapUp(toolName: "mcp__ccd_turn__wrap_up", input: Self.input))
		#expect(wrapUp.recap == "Deleted the worktree.")
		#expect(wrapUp.ask == "Delete the build folders too?")
		#expect(wrapUp.actions == ["Delete them", "Keep them"], "an empty label is no choice")
	}

	@Test func matchesTheToolBySuffixLikeThePendingAskScan() {
		#expect(WrapUp(toolName: "mcp__some_host__ccd_turn__wrap_up", input: Self.input) != nil)
		#expect(WrapUp(toolName: "mcp__ccd_turn__update_plan", input: Self.input) == nil)
	}

	@Test func aBoxWithNothingToShowIsNotOne() {
		#expect(WrapUp(toolName: "mcp__ccd_turn__wrap_up", input: .object(["recap": .string(" ")])) == nil)
		#expect(WrapUp(toolName: "mcp__ccd_turn__wrap_up", input: .object(["ask": .string("Ship it?")]))?.recap == nil)
	}
}
