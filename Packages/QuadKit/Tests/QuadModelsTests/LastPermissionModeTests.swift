import Foundation
import Testing
@testable import QuadModels

/// `lastPermissionMode`: the mode of whichever comes last, a `user` line that records one or a `permission-mode` line.
struct LastPermissionModeTests {
	static func user(_ mode: String?, uuid: String = UUID().uuidString) -> String {
		let field = mode.map { #","permissionMode":"\#($0)""# } ?? ""
		return #"{"type":"user","uuid":"\#(uuid)","message":{"role":"user","content":"hi"}\#(field)}"#
	}

	static let assistant = #"{"type":"assistant","uuid":"a","permissionMode":"plan","message":{"id":"m","role":"assistant","content":[{"type":"text","text":"ok"}]}}"#
	static func modeLine(_ mode: String) -> String { #"{"type":"permission-mode","permissionMode":"\#(mode)","sessionId":"s"}"# }
	static let system = #"{"type":"system","subtype":"informational","uuid":"s1","permissionMode":"plan","content":"x"}"#

	static func entries(_ lines: [String]) throws -> [TranscriptEntry] {
		try lines.map { try JSONLines.decode(TranscriptEntry.self, from: $0) }
	}

	@Test func noneRecorded() throws {
		#expect(try Self.entries([]).lastPermissionMode == nil)
		#expect(try Self.entries([Self.user(nil), Self.assistant]).lastPermissionMode == nil)
	}

	@Test func oneRecorded() throws {
		#expect(try Self.entries([Self.user("auto"), Self.assistant]).lastPermissionMode == "auto")
	}

	@Test func severalRecordedTakesTheNewest() throws {
		#expect(try Self.entries([Self.user("auto"), Self.assistant, Self.user("auto"), Self.user(nil)]).lastPermissionMode == "auto")
	}

	@Test func changedMidSession() throws {
		#expect(try Self.entries([Self.user("default"), Self.assistant, Self.user("acceptEdits"), Self.assistant]).lastPermissionMode == "acceptEdits")
	}

	@Test func unknownValueIsReturnedUnchecked() throws {
		#expect(try Self.entries([Self.user("auto"), Self.user("futureMode")]).lastPermissionMode == "futureMode")
	}

	@Test func nonUserLinesAreIgnored() throws {
		#expect(try Self.entries([Self.user("auto"), Self.assistant, Self.system]).lastPermissionMode == "auto")
	}

	@Test func decodesPermissionModeLine() throws {
		#expect(try Self.entries([Self.modeLine("plan")]) == [.permissionMode(sessionId: "s", mode: "plan")])
	}

	@Test func permissionModeLineAfterLastUserWins() throws {
		#expect(try Self.entries([Self.user("auto"), Self.assistant, Self.modeLine("plan")]).lastPermissionMode == "plan")
		#expect(try Self.entries([Self.modeLine("plan")]).lastPermissionMode == "plan")
	}

	@Test func permissionModeLineBeforeLastUserLoses() throws {
		#expect(try Self.entries([Self.user("auto"), Self.modeLine("plan"), Self.user("default")]).lastPermissionMode == "default")
		#expect(try Self.entries([Self.modeLine("plan"), Self.user(nil)]).lastPermissionMode == "plan")
	}

	@Test func malformedPermissionModeLineIsIgnored() throws {
		let lines = [#"{"type":"permission-mode","sessionId":"s"}"#, #"{"type":"permission-mode","permissionMode":7}"#]
		let entries = try Self.entries([Self.user("auto")] + lines)
		#expect(entries.dropFirst().allSatisfy { if case .unknown(let entry) = $0 { entry.type == "permission-mode" } else { false } })
		#expect(entries.lastPermissionMode == "auto")
	}

	@Test func wrongTypeDecodesAsNil() throws {
		let line = #"{"type":"user","uuid":"u","message":{"role":"user","content":"hi"},"permissionMode":3}"#
		let entries = try Self.entries([Self.user("plan"), line])
		guard case .user(let message) = entries[1] else { Issue.record("not a user entry"); return }
		#expect(message.permissionMode == nil)
		#expect(entries.lastPermissionMode == "plan")
	}
}
