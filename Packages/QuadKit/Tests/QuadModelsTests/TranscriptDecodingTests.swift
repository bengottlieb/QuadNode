import Foundation
import Testing
@testable import QuadModels

struct TranscriptDecodingTests {
	let entries: [TranscriptEntry]

	init() throws {
		entries = try Fixtures.transcript("transcript-sample")
	}

	@Test func decodesEveryLine() {
		#expect(entries.count == 22)
		#expect(entries.map(\.type).filter { $0 == "assistant" }.count == 4)
	}

	@Test func keepsUnknownTypesRaw() throws {
		guard case .unknown(let entry) = try #require(entries.last) else { Issue.record("expected unknown"); return }
		#expect(entry.type == "brand-new-entry-type")
		#expect(entry.raw["whatever"]?.arrayValue?.count == 3)
		#expect(entries.contains { $0.type == "file-history-snapshot" })
		#expect(entries.contains { $0.type == "queue-operation" })
	}

	@Test func decodesUserStringContentAndChain() throws {
		guard case .user(let user) = entries[3] else { Issue.record("expected user"); return }
		#expect(user.message.content == [.text("Rename foo to bar in Demo.swift")])
		#expect(user.envelope.parentUuid == "u0000000-0000-4000-8000-000000000001")
		#expect(user.envelope.isSidechain == false)
		#expect(user.envelope.date != nil)
		guard case .user(let meta) = entries[4] else { Issue.record("expected user"); return }
		#expect(meta.envelope.isMeta == true)
	}

	@Test func decodesAssistantBlocks() throws {
		guard case .assistant(let thinking) = entries[5], case .assistant(let edit) = entries[6] else { Issue.record("expected assistants"); return }
		#expect(thinking.message.id == edit.message.id)
		#expect(thinking.message.content == [.thinking(text: "", signature: "CAQSwAUKEAgTGAI4AUII")])
		guard case .toolUse(let use) = edit.message.content.first else { Issue.record("expected tool_use"); return }
		#expect(use.name == "Edit")
		#expect(use.input["replace_all"]?.boolValue == false)
		#expect(edit.message.usage?.outputTokens == 40)
	}

	@Test func decodesToolResults() throws {
		guard case .user(let result) = entries[7], case .toolResult(let block) = result.message.content.first else { Issue.record("expected tool_result"); return }
		#expect(block.toolUseId == "toolu_01EDIT")
		#expect(block.isError == false)
		#expect(result.toolUseResult?["structuredPatch"]?.arrayValue?.count == 1)
		#expect(result.sourceToolAssistantUUID == "u0000000-0000-4000-8000-000000000005")
		guard case .user(let image) = entries[10], case .toolResult(let mixed) = image.message.content.first else { Issue.record("expected tool_result"); return }
		#expect(mixed.text == "Screenshot captured")
	}

	@Test func decodesMetadataEntries() {
		#expect(entries.contains(.customTitle(sessionId: "11111111-2222-4333-8444-555555555555", title: "Rename foo")))
		#expect(entries.contains(.agentName(sessionId: "11111111-2222-4333-8444-555555555555", name: "Rename foo")))
		#expect(entries.contains(.summary(summary: "Renamed foo to bar", leafUuid: "u0000000-0000-4000-8000-00000000000a")))
		#expect(entries.contains { if case .lastPrompt(_, let prompt, _) = $0 { prompt?.hasPrefix("Rename") == true } else { false } })
	}

	@Test func decodesCompactBoundary() throws {
		let boundary = entries.compactMap { if case .system(let system) = $0, system.subtype == "compact_boundary" { system } else { nil } }.first
		let system = try #require(boundary)
		#expect(system.envelope.parentUuid == nil)
		#expect(system.envelope.logicalParentUuid == "u0000000-0000-4000-8000-00000000000a")
	}

	@Test func knownTypeWithMissingFieldsFallsBackToUnknown() throws {
		let entry = try JSONLines.decode(TranscriptEntry.self, from: #"{"type":"assistant","uuid":"x","noMessage":true}"#)
		guard case .unknown(let unknown) = entry else { Issue.record("expected unknown"); return }
		#expect(unknown.type == "assistant")
		#expect(unknown.envelope?.uuid == "x")
	}
}
