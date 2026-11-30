import Foundation
@testable import QuadGuardCore

/// A temp directory with a transcript and a guard store, plus builders for transcript lines
/// shaped like the CLI's (2.1.332).
struct GuardFixture {
	static let session = "6c4a4406-6be8-4ec0-8345-f7c357fa5965"
	let directory: URL
	let store: GuardStore
	var transcript: URL { directory.appending(path: "\(Self.session).jsonl") }
	var path: String { transcript.path(percentEncoded: false) }

	init(alive: Set<Int32> = [100, 200]) throws {
		directory = FileManager.default.temporaryDirectory.appending(path: "guard-tests-\(UUID().uuidString)")
		try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
		store = GuardStore(directory: directory.appending(path: "state"), isAlive: { alive.contains($0) })
	}

	func engine(entrypoint: String? = "sdk-cli") -> GuardEngine {
		GuardEngine(store: store, ownEntrypoint: entrypoint)
	}

	func input(prompt: String = "hello", promptId: String? = "p-own", source: String? = nil) -> HookInput {
		HookInput(sessionId: Self.session, transcriptPath: path, source: source, prompt: prompt, promptId: promptId)
	}

	func append(_ lines: [String]) throws {
		if !FileManager.default.fileExists(atPath: path) { FileManager.default.createFile(atPath: path, contents: nil) }
		let handle = try FileHandle(forWritingTo: transcript)
		try handle.seekToEnd()
		try handle.write(contentsOf: Data(lines.map { $0 + "\n" }.joined().utf8))
		try handle.close()
	}

	func remove() {
		try? FileManager.default.removeItem(at: directory)
	}

	static func prompt(_ text: String, promptId: String, entrypoint: String = "sdk-cli", origin: String = "sdk") -> String {
		#"{"parentUuid":"a","isSidechain":false,"promptId":"\#(promptId)","type":"user","message":{"role":"user","content":"\#(text)"},"uuid":"\#(UUID().uuidString)","promptSource":"sdk","turnOrigin":"\#(origin)","entrypoint":"\#(entrypoint)","sessionId":"\#(session)"}"#
	}

	static func reply(_ text: String, entrypoint: String = "sdk-cli", model: String = "claude-haiku-5-5") -> String {
		#"{"parentUuid":"b","isSidechain":false,"message":{"model":"\#(model)","role":"assistant","content":[{"type":"text","text":"\#(text)"}]},"type":"assistant","uuid":"\#(UUID().uuidString)","entrypoint":"\#(entrypoint)","sessionId":"\#(session)"}"#
	}

	static func toolResult(promptId: String, entrypoint: String = "sdk-cli") -> String {
		#"{"parentUuid":"c","isSidechain":false,"promptId":"\#(promptId)","type":"user","message":{"role":"user","content":[{"type":"tool_result","tool_use_id":"t","content":"ok"}]},"uuid":"\#(UUID().uuidString)","entrypoint":"\#(entrypoint)","sessionId":"\#(session)"}"#
	}

	/// What the CLI writes between a Stop hook and the next prompt (observed live), plus other bookkeeping.
	static let metadata: [String] = [
		#"{"type":"last-prompt","lastPrompt":"hi","leafUuid":"x","sessionId":"\#(session)"}"#,
		#"{"type":"session-owner","accountUuid":"u","organizationUuid":"o","sessionId":"\#(session)"}"#,
		#"{"type":"atis-latch","atis":"","sessionId":"\#(session)"}"#,
		#"{"parentUuid":"x","isSidechain":false,"type":"system","subtype":"stop_hook_summary","hookCount":1,"uuid":"s1","entrypoint":"cli","sessionId":"\#(session)"}"#,
		#"{"type":"queue-operation","operation":"enqueue","content":"hi","sessionId":"\#(session)"}"#,
		#"{"type":"custom-title","customTitle":"T","sessionId":"\#(session)"}"#,
		#"{"type":"file-history-snapshot","messageId":"m","snapshot":{}}"#,
		#"{"parentUuid":"s1","isSidechain":false,"type":"attachment","attachment":{"type":"date"},"uuid":"a1","entrypoint":"cli","sessionId":"\#(session)"}"#,
		#"{"type":"api-request-blob","hash":"h","message":{"type":"user","content":"x"},"sessionId":"\#(session)"}"#,
		#"{"parentUuid":"a1","isSidechain":false,"isMeta":true,"promptId":"meta","type":"user","message":{"role":"user","content":"<system-reminder>x</system-reminder>"},"uuid":"m1","entrypoint":"cli","sessionId":"\#(session)"}"#,
		#"{"parentUuid":"m1","isSidechain":false,"promptId":"tn","type":"user","turnOrigin":"task_notification","promptSource":"system","message":{"role":"user","content":"<task-notification>done</task-notification>"},"uuid":"n1","entrypoint":"sdk-cli","sessionId":"\#(session)"}"#,
		#"{"parentUuid":"n1","isSidechain":false,"promptId":"cmd","type":"user","message":{"role":"user","content":"<command-name>/model</command-name>"},"uuid":"c1","entrypoint":"sdk-cli","sessionId":"\#(session)"}"#,
		#"{"parentUuid":"c1","isSidechain":false,"type":"assistant","message":{"model":"<synthetic>","role":"assistant","content":[{"type":"text","text":"No response requested."}]},"uuid":"y1","entrypoint":"cli","sessionId":"\#(session)"}"#,
		#"{"parentUuid":"y1","isSidechain":true,"promptId":"side","type":"user","message":{"role":"user","content":"subagent task"},"uuid":"z1","entrypoint":"cli","sessionId":"\#(session)"}"#,
	]
}
