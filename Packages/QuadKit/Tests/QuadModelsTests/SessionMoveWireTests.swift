import Foundation
import Testing
@testable import QuadModels

/// The move wire values (docs/protocol.md §9): `SessionMove` steps, the offer, a live state's `move` and a
/// session's `movedTo`, and how older or newer nodes read them.
struct SessionMoveWireTests {
	private let id = UUID()
	private let sentAt = Date(timeIntervalSince1970: 1_800_000_000)

	private func move(_ step: SessionMove.Step) -> SessionMove {
		SessionMove(moveID: id, senderNodeID: "a", recipientNodeID: "b", sessionID: "s1", sentAt: sentAt, step: step)
	}

	static let offer = SessionMoveOffer(availability: .available, size: 1_234_567, gitBranch: "main", uncommittedChanges: .dirty(count: 3), workingDirectory: "/Users/me/App/Sub", projectRoot: "/Users/me/App", prefixSHA256: "ab12")

	@Test(arguments: [
		SessionMove.Step.prepare(existingSize: nil), .prepare(existingSize: 4096), .offer(SessionMoveWireTests.offer), .offer(SessionMoveOffer(availability: .blocked(reason: "A turn is running"), size: 0)),
		.start(existing: nil), .start(existing: SessionMoveCopy(size: 10, sha256: "ff")), .ack(offset: 262_144), .received(sha256: "00ff"),
		.commit, .installed, .abort(reason: "Nothing changed on either Mac"),
	])
	func stepsRoundTrip(step: SessionMove.Step) throws {
		let original = move(step)
		#expect(try SessionMove.decode(original.encoded()) == original)
	}

	@Test func unknownOrUnreadableStepsReadAsUnknown() throws {
		let base = #"{"moveID":"\#(id.uuidString)","senderNodeID":"a","recipientNodeID":"b","sessionID":"s","sentAt":"2026-12-07T10:00:00Z""#
		#expect(try SessionMove.decode(Data((base + #","step":"teleport","more":1}"#).utf8)).step == .unknown("teleport"))
		#expect(try SessionMove.decode(Data((base + "}").utf8)).step == .unknown(""))
		#expect(try SessionMove.decode(Data((base + #","step":"ack"}"#).utf8)).step == .unknown("ack"))
		#expect(try SessionMove.decode(Data((base + #","step":"ack","offset":-1}"#).utf8)).step == .unknown("ack"))
		#expect(try SessionMove.decode(Data((base + #","step":"received"}"#).utf8)).step == .unknown("received"))
		#expect(try SessionMove.decode(Data((base + #","step":"offer","offer":7}"#).utf8)).step == .unknown("offer"))
		#expect(try SessionMove.decode(Data((base + #","step":"abort"}"#).utf8)).step == .abort(reason: ""))
		#expect(try SessionMove.decode(Data((base + #","step":"start","existing":{"size":"x"}}"#).utf8)).step == .start(existing: nil))
		let undated = #"{"moveID":"\#(id.uuidString)","senderNodeID":"a","recipientNodeID":"b","sessionID":"s","step":"commit"}"#
		#expect(try SessionMove.decode(Data(undated.utf8)).sentAt == .distantPast)
		#expect(throws: (any Error).self) { try SessionMove.decode(Data(#"{"senderNodeID":"a","recipientNodeID":"b","sessionID":"s","step":"commit"}"#.utf8)) }
	}

	@Test func offerIsTolerant() throws {
		let empty = try NodeSnapshot.decoder().decode(SessionMoveOffer.self, from: Data("{}".utf8))
		#expect(empty == SessionMoveOffer(availability: .blocked(reason: ""), size: 0))
		let newer = try NodeSnapshot.decoder().decode(SessionMoveOffer.self, from: Data(#"{"availability":{"status":"later"},"size":5,"uncommittedChanges":{"state":"conflicted"},"extra":true}"#.utf8))
		#expect(newer.availability == .blocked(reason: ""))
		#expect(newer.size == 5)
		#expect(newer.uncommittedChanges == .unknown)
		let json = try #require(String(data: NodeSnapshot.encoder().encode(Self.offer), encoding: .utf8))
		#expect(json.contains(#""uncommittedChanges":{"count":3,"state":"dirty"}"#))
	}

	@Test(arguments: [UncommittedChanges.clean, .dirty(count: 12), .unknown])
	func uncommittedChangesRoundTrip(changes: UncommittedChanges) throws {
		#expect(try JSONDecoder().decode(UncommittedChanges.self, from: JSONEncoder().encode(changes)) == changes)
	}

	@Test func liveStateMoveRoundTripsAndOlderOwnersHaveNone() throws {
		let state = SessionLiveState(ownerNodeID: "o", sessionID: "s", reason: .notHosted, takeOver: .available, move: .blocked(reason: "Turn on control from other Macs"))
		#expect(try SessionLiveState.decode(state.encoded()) == state)
		let older = try SessionLiveState.decode(Data(#"{"ownerNodeID":"o","sessionID":"s","canControl":false,"reason":"notHosted","takeOver":{"status":"available"}}"#.utf8))
		#expect(older.move == nil)
		#expect(older.takeOver == .available)
		let newer = try SessionLiveState.decode(Data(#"{"ownerNodeID":"o","sessionID":"s","canControl":true,"move":{"status":"warp"}}"#.utf8))
		#expect(newer.move == nil)
		#expect(try !#require(String(data: SessionLiveState(ownerNodeID: "o", sessionID: "s", reason: nil).encoded(), encoding: .utf8)).contains("move"))
	}

	@Test func sessionMovedToRoundTripsAndIsOptional() throws {
		var session = NodeSession(id: "s", rawID: "s", provider: "claude", modified: sentAt, project: "p", phase: "inactive")
		let plain = try NodeSnapshot.encoder().encode(session)
		#expect(try !#require(String(data: plain, encoding: .utf8)).contains("movedTo"))
		#expect(try NodeSnapshot.decoder().decode(NodeSession.self, from: plain).movedTo == nil)
		session.movedTo = NodeSession.MovedTo(nodeID: "b", nodeName: "Studio")
		#expect(try NodeSnapshot.decoder().decode(NodeSession.self, from: NodeSnapshot.encoder().encode(session)) == session)
		let unnamed = #"{"id":"s","modified":"2026-12-07T10:00:00Z","project":"p","movedTo":{"nodeID":"b"}}"#
		#expect(try NodeSnapshot.decoder().decode(NodeSession.self, from: Data(unnamed.utf8)).movedTo == NodeSession.MovedTo(nodeID: "b", nodeName: ""))
		let broken = #"{"id":"s","modified":"2026-12-07T10:00:00Z","project":"p","movedTo":{"nodeName":"Studio"}}"#
		#expect(try NodeSnapshot.decoder().decode(NodeSession.self, from: Data(broken.utf8)).movedTo == nil)
	}
}
