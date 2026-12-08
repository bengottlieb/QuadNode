import Foundation
import Nearby
import QuadModels
@testable import QuadLink

/// Moving `s1` from the owner to the follower through `LinkedNodes`: the owner's and the follower's move fakes, a big
/// transcript, the steps and chunks sent, and running a whole move.
extension LinkedNodes {
	static func moveSettings() -> FollowSettings {
		var settings = controlSettings()
		settings.move.tick = .milliseconds(20)
		settings.move.nearbyWindow = 512 << 10
		return settings
	}

	static func cloudMoveSettings() -> FollowSettings {
		var settings = cloudSettings()
		settings.move.tick = .milliseconds(20)
		settings.move.cloudWindow = 2
		return settings
	}

	/// The owner moves `s1` with `FakeMoveOwner`, with control allowed; the follower receives with `FakeMoveReceiver`.
	func offerMove(existing: Data? = nil) -> (FakeMoveOwner, FakeMoveReceiver) {
		let moveOwner = FakeMoveOwner(transcript: transcript)
		let receiver = FakeMoveReceiver(folder: root.appending(path: "Moves"), existing: existing)
		owner.moveOwner = moveOwner
		owner.allowsRemoteControl = true
		follower.moveReceiver = receiver
		return (moveOwner, receiver)
	}

	/// Appends one line of about `bytes` of random base64 (it compresses little) to the transcript.
	func writeBigLine(bytes: Int) throws {
		let random = Data((0..<(bytes * 3 / 4)).map { _ in UInt8.random(in: 0...255) }).base64EncodedString()
		let handle = try FileHandle(forWritingTo: transcript)
		defer { try? handle.close() }
		try handle.seekToEnd()
		try handle.write(contentsOf: Data(#"{"big":"\#(random)"}"#.utf8 + [10]))
	}

	/// Asks to move `s1` to the follower and waits for the offer.
	func prepareMove() async -> UUID {
		let id = follower.prepareMove(Self.key)
		_ = await Self.soon { if case .offered? = self.follower.incomingMoves[id]?.status { true } else { self.follower.incomingMoves[id]?.isFinished == true } }
		return id
	}

	/// Prepares, confirms, and waits until the move ends; its final state.
	func move() async -> IncomingMove? {
		let id = await prepareMove()
		follower.confirmMove(id)
		_ = await Self.soon { self.follower.incomingMoves[id]?.isFinished == true }
		return follower.incomingMoves[id]
	}

	/// Hands `step` to the owner as if the follower had sent it over the local network.
	func deliverMove(_ step: SessionMove.Step, id: UUID) throws {
		let move = SessionMove(moveID: id, senderNodeID: "follower", recipientNodeID: "owner", sessionID: "s1", step: step)
		ownerTransport.emit(.messageReceived(SessionMoveMessage(move: try move.encoded()), from: LinkSample.peer("follower-peer")))
	}

	/// The move steps the owner sent over the local network, and its chunks.
	var ownerSteps: [SessionMove.Step] {
		ownerTransport.messages.compactMap { ($0 as? SessionMoveMessage).flatMap { try? SessionMove.decode($0.move).step } }
	}

	var moveChunksSent: [SessionMoveChunk] {
		ownerTransport.messages.compactMap { ($0 as? SessionMoveChunkMessage).flatMap { try? SessionMoveChunk.decode($0.chunk) } }
	}

	var transcriptBytes: Data { (try? Data(contentsOf: transcript)) ?? Data() }

	/// Polls (yielding the main actor) until `condition` holds or `seconds` pass.
	static func soon(seconds: Double = 10, _ condition: () -> Bool) async -> Bool {
		let deadline = Date.now.addingTimeInterval(seconds)
		while !condition(), Date.now < deadline { try? await Task.sleep(for: .milliseconds(10)) }
		return condition()
	}
}
