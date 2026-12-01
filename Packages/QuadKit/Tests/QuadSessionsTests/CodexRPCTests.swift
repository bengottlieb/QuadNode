import Foundation
import QuadModels
import Testing
@testable import QuadSessions

#if os(macOS)
	@Suite struct CodexRPCTests {
		@Test func sharedConnectionPagesBothListsAndItems() async throws {
			let server = try FakeHistoryService()
			defer { server.remove() }
			async let listing = server.client.sessions()
			async let history = server.client.items(for: "example")
			let (sessions, items) = try await (listing, history)
			#expect(sessions.map(\.rawID) == ["active", "older", "archived"])
			#expect(sessions.last?.isArchived == true)
			#expect(sessions.filter(\.isAutomation).map(\.rawID) == ["older"])
			#expect(sessions.first?.gitBranch == "main")
			#expect(items.map(\.kind) == [.assistantText("first"), .assistantText("second")])
			#expect(items.first?.date == Date(timeIntervalSince1970: 1.234))
			let calls = try String(contentsOf: server.directory.appending(path: "calls"), encoding: .utf8)
			#expect(calls.components(separatedBy: "initialize\n").count - 1 == 1)
			#expect(calls.contains("proxy\n"))
		}

		@Test func legacyHistoryFallsBackToFullTurnPages() async throws {
			let server = try FakeHistoryService()
			defer { server.remove() }
			let items = try await server.client.items(for: "legacy")
			#expect(items.map(\.kind) == [.systemNotice("This message is unavailable."), .assistantText("second")])
			#expect(items.last?.date == Date(timeIntervalSince1970: 2))
		}

		@Test func olderServerExposesTurnsInsideSessionRead() async throws {
			let server = try FakeHistoryService()
			defer { server.remove() }
			#expect(try await server.client.items(for: "older").map(\.kind) == [.systemNotice("This message is unavailable.")])
		}

		@Test func repeatedCursorFailsAndConnectionRemainsUsable() async throws {
			let server = try FakeHistoryService()
			defer { server.remove() }
			await #expect(throws: CodexHistoryError.self) { try await server.client.items(for: "loop") }
			#expect(try await server.client.items(for: "example").count == 2)
		}
		@Test func disconnectedServerIsReplacedForNextRequest() async throws {
			let server = try FakeHistoryService()
			defer { server.remove() }
			await #expect(throws: CodexHistoryError.self) { try await server.client.items(for: "disconnect") }
			#expect(try await server.client.items(for: "example").count == 2)
		}

		@Test func cancellingOneRequestKeepsOtherReadsAvailable() async throws {
			let server = try FakeHistoryService()
			defer { server.remove() }
			let stalled = Task { try await server.client.items(for: "stalled") }
			try await waitUntil {
				let log = try? String(contentsOf: server.directory.appending(path: "calls"), encoding: .utf8)
				return log?.contains("thread/items/list") == true
			}
			stalled.cancel()
			await #expect(throws: CancellationError.self) { try await stalled.value }
			#expect(try await server.client.items(for: "example").count == 2)
		}

	}

	private struct FakeHistoryService {
		let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
		let client: CodexHistoryClient

		init() throws {
			try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
			let binary = directory.appending(path: "fake-cli")
			try Data(Self.program.utf8).write(to: binary)
			try FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: binary.path)
			client = CodexHistoryClient(executable: binary, environment: ["HOME": directory.path, "PATH": "/usr/bin:/bin"])
		}

		func remove() { try? FileManager.default.removeItem(at: directory) }

		static let program = #"""
		#!/usr/bin/python3
		import json, os, sys
		with open(os.path.join(os.environ["HOME"], "calls"), "a", buffering=1) as log:
		    if sys.argv[-1] == "proxy":
		        print("proxy", file=log)
		        sys.exit(1)
		    for line in sys.stdin:
		        request = json.loads(line)
		        method, p = request["method"], request.get("params", {})
		        print(method, file=log)
		        if method == "initialized": continue
		        second = p.get("cursor") is not None
		        cursor = None if second else "next"
		        item = {"id":"2" if second else "1", "type":"agentMessage", "text":"second" if second else "first"}
		        if not second and p.get("threadId") in ("legacy", "older"):
		            item["moderation"] = {"moderated":True,"display":{"version":1,"mode":"block","reason":{"kind":"cyber"}}}
		        if method == "initialize": result = {}
		        elif method == "thread/list":
		            assert p["useStateDbOnly"] and p["modelProviders"] == []
		            name = "archived" if p["archived"] else ("older" if second else "active")
		            source = {"threadSource":"automation"} if name == "older" else ({"threadSource":"desktop"} if name == "active" else {})
		            result = {"data":[{"id":name, **source, "gitInfo":{"branch":"main"}, "updatedAt":{"active":3,"older":2,"archived":1}[name]}],
		                      "nextCursor":None if p["archived"] else cursor}
		        elif method == "thread/items/list":
		            assert p["sortDirection"] == "asc"
		            if p["threadId"] == "disconnect": sys.exit(0)
		            if p["threadId"] == "stalled": continue
		            if p["threadId"] in ("legacy", "older"):
		                print(json.dumps({"id":request["id"], "error":{"code":-32601,"message":"not supported yet"}}), flush=True)
		                continue
		            result = {"data":[{"item":item, "turnId":"t", "startedAtMs":1234}],
		                      "nextCursor":"same" if p["threadId"] == "loop" else cursor}
		        elif method == "thread/turns/list":
		            if p["threadId"] == "older":
		                print(json.dumps({"id":request["id"], "error":{"code":-32601,"message":"method not found"}}), flush=True)
		                continue
		            assert p["sortDirection"] == "asc" and p["itemsView"] == "full" and p["threadId"] == "legacy"
		            result = {"data":[{"id":"t","items":[item],"startedAt":1 if not second else 2}], "nextCursor":cursor}
		        elif method == "thread/read":
		            assert p == {"threadId":"older","includeTurns":True}
		            result = {"thread":{"turns":[{"id":"t","items":[item]}]}}
		        else: raise ValueError(method)
		        print(json.dumps({"method":"notice", "params":{}}))
		        print(json.dumps({"id":request["id"], "result":result}), flush=True)
		"""#
	}
#endif
