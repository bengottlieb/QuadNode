import Foundation
import Testing
@testable import QuadModels

struct QueuedCommandTests {
	static func command(_ json: String) throws -> QueuedCommand? {
		QueuedCommand(try JSONLines.decode(JSONValue.self, from: json))
	}

	@Test func humanPromptsAreThoseFromAPersonOrWithoutAnOrigin() throws {
		#expect(try Self.command(#"{"type":"queued_command","prompt":"hi","commandMode":"prompt","origin":{"kind":"human"}}"#)?.isHumanPrompt == true)
		#expect(try Self.command(#"{"type":"queued_command","prompt":"hi","commandMode":"prompt"}"#)?.isHumanPrompt == true)
		#expect(try Self.command(#"{"type":"queued_command","prompt":"r","commandMode":"prompt","origin":{"kind":"peer"}}"#)?.isHumanPrompt == false)
		#expect(try Self.command(#"{"type":"queued_command","prompt":"<task-notification/>","commandMode":"task-notification"}"#)?.isHumanPrompt == false)
		#expect(try Self.command(#"{"type":"queued_command","prompt":"c","origin":{"kind":"coordinator"}}"#)?.isHumanPrompt == false)
		#expect(try Self.command(#"{"type":"date","date":"today"}"#) == nil)
	}

	@Test func contentBlockPromptsKeepTheirText() throws {
		let command = try #require(try Self.command(#"{"type":"queued_command","prompt":[{"type":"image","source":{}},{"type":"text","text":"look"},{"type":"text","text":"here"}],"commandMode":"prompt","origin":{"kind":"human"}}"#))
		#expect(command.prompt == "look\nhere")
	}

	@Test func attachmentEntriesExposeTheirQueuedCommand() throws {
		let line = #"{"parentUuid":"a","isSidechain":false,"attachment":{"type":"queued_command","prompt":"build first","commandMode":"prompt","origin":{"kind":"human"},"humanTurn":true,"future":1},"type":"attachment","uuid":"b","timestamp":"2026-11-30T11:00:00.000Z"}"#
		guard case .attachment(let attachment) = try JSONLines.decode(TranscriptEntry.self, from: Data(line.utf8)) else { Issue.record("not an attachment"); return }
		#expect(attachment.queuedCommand?.prompt == "build first")
		#expect(attachment.attachment["future"]?.doubleValue == 1, "unmodeled fields stay in the raw JSON")
	}
}
