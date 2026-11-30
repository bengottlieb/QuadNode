import Foundation
import Testing
import QuadModels
@testable import QuadUI

struct PermissionSuggestionTests {
	@Test func recordedWriteSuggestionIsAcceptEditsThisSession() throws {
		let approval = try #require(try Fixtures.streamMessages("control-can-use-tool-recorded").lazy.compactMap { message -> PermissionRequest? in
			if case .controlRequest(let request) = message, case .canUseTool(let permission) = request.body { permission } else { nil }
		}.first)
		#expect(approval.suggestions.map(\.title) == ["Auto-accept edits this session"])
	}

	@Test func describesRules() throws {
		let json = try JSONLines.decode(JSONValue.self, from: #"{"type":"addRules","rules":[{"toolName":"Bash","ruleContent":"git push *"}],"behavior":"allow","destination":"localSettings"}"#)
		#expect(PermissionSuggestion(json: json, id: 0).title == "Always allow `git push *` in this project (just you)")
		let read = try JSONLines.decode(JSONValue.self, from: #"{"type":"addRules","rules":[{"toolName":"Read","ruleContent":"//tmp/**"}],"behavior":"allow","destination":"session"}"#)
		#expect(PermissionSuggestion(json: read, id: 0).title == "Always allow `Read(//tmp/**)` this session")
	}

	@Test func compoundBashRuleIsSplitPerSubcommand() throws {
		let json = try JSONLines.decode(JSONValue.self, from: #"{"type":"addRules","rules":[{"toolName":"Bash","ruleContent":"touch x && ls -l x"}],"behavior":"allow","destination":"localSettings"}"#)
		let suggestion = PermissionSuggestion(json: json, id: 0)
		#expect(suggestion.title == "Always allow `touch x` and `ls -l x` in this project (just you)")
		#expect(suggestion.plainTitle == "Always allow “touch x” and “ls -l x” in this project (just you)")
		let expected = try JSONLines.decode(JSONValue.self, from: #"{"type":"addRules","rules":[{"toolName":"Bash","ruleContent":"touch x"},{"toolName":"Bash","ruleContent":"ls -l x"}],"behavior":"allow","destination":"localSettings"}"#)
		#expect(suggestion.json == expected)
	}
}
