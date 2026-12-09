import Foundation
import Nearby
import QuadModels
import Synchronization
@testable import QuadLink

/// Two links joined through fake transports, an owner (node `owner`, serving `s1` from a temp transcript) and a follower
/// (node `follower`, mirroring into a temp folder): what one sends arrives at the other. `dropChunks` loses that many
/// of the owner's next transcript chunks. With a `hub`, both have an iCloud side too (`LinkedNodes+Cloud.swift`); with
/// `ownerMirror`, the owner can follow the follower's sessions too.
@MainActor final class LinkedNodes {
	static let key = TranscriptFollowKey(nodeID: "owner", sessionID: "s1")
	static let served = ServedFollow.Key(follower: "follower", session: "s1")

	let root = FileManager.default.temporaryDirectory.appending(path: "LinkedNodes-\(UUID().uuidString)")
	let ownerTransports = FakeTransports()
	let followerTransports = FakeTransports()
	let dropChunks = ChunkDrops()
	let owner: NodeLink
	let follower: NodeLink
	let ownerCloud: FakeCloud?
	let followerCloud: FakeCloud?

	var transcript: URL { root.appending(path: "s1.jsonl") }
	var mirror: TranscriptMirror { follower.mirror! }
	var ownerTransport: FakeTransport { ownerTransports.last! }
	/// The transcript chunks the owner has sent (lost ones included).
	var chunksSent: [TranscriptChunk] {
		ownerTransport.messages.compactMap { ($0 as? TranscriptChunkMessage).flatMap { try? TranscriptChunk.decode($0.chunk) } }
	}

	init(settings: FollowSettings, hub: FakeCloudHub? = nil, ownerMirror: Bool = false) throws {
		try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
		ownerCloud = hub.map { FakeCloud(hub: $0) }
		followerCloud = hub.map { FakeCloud(hub: $0) }
		owner = NodeLink(nodeInfo: { NodeInfo(id: "owner", name: "Studio", appVersion: "1.0") }, keys: FixedNodeLinkKey(LinkSample.key), makeTransport: ownerTransports.make, cloud: ownerCloud, broadcastInterval: .milliseconds(20), cloudSettleDelay: .zero, mirror: ownerMirror ? TranscriptMirror(directory: root.appending(path: "owner-mirror")) : nil, followSettings: settings)
		follower = NodeLink(nodeInfo: { NodeInfo(id: "follower", name: "Laptop", appVersion: "1.0") }, keys: FixedNodeLinkKey(LinkSample.key), makeTransport: followerTransports.make, cloud: followerCloud, broadcastInterval: .milliseconds(20), cloudSettleDelay: .zero, mirror: TranscriptMirror(directory: root.appending(path: "mirror")), followSettings: settings)
		let transcript = transcript
		owner.transcriptLocator = { follow in follow.sessionID == "s1" ? transcript : nil }
	}

	/// Starts both links, connects them, and waits until the follower lists the owner.
	func connect() async throws {
		owner.start()
		follower.start()
		guard await LinkSample.eventually({ self.owner.state.isOn && self.follower.state.isOn }) else { throw LinkTimeout() }
		let ownerSide = ownerTransport
		let followerSide = followerTransports.last!
		let dropChunks = dropChunks
		ownerSide.setRelay { message in
			if message is TranscriptChunkMessage, dropChunks.takeOne() { return }
			followerSide.emit(.messageReceived(message, from: LinkSample.peer("owner-peer")))
		}
		followerSide.setRelay { message in ownerSide.emit(.messageReceived(message, from: LinkSample.peer("follower-peer"))) }
		owner.publish(LinkSample.snapshot(node: "owner", sessions: ["s1"]))
		ownerSide.emit(.peerConnected(LinkSample.peer("follower-peer")))
		followerSide.emit(.peerConnected(LinkSample.peer("owner-peer")))
		guard await LinkSample.eventually({ self.follower.remoteNodes["owner"]?.isConnected == true }) else { throw LinkTimeout() }
	}

	/// Appends lines `{"n":<index>}` for `range` to the owner's transcript.
	func write(_ range: Range<Int>) throws {
		let text = range.map { #"{"n":\#($0)}"# + "\n" }.joined()
		if !FileManager.default.fileExists(atPath: transcript.path) { FileManager.default.createFile(atPath: transcript.path, contents: nil) }
		let handle = try FileHandle(forWritingTo: transcript)
		defer { try? handle.close() }
		try handle.seekToEnd()
		try handle.write(contentsOf: Data(text.utf8))
	}

	/// What the follower's mirror holds, as bytes.
	func mirrored() -> Data {
		(try? Data(contentsOf: mirror.linesURL(Self.key))) ?? Data()
	}

	func stop() async {
		await owner.stop()
		await follower.stop()
		try? FileManager.default.removeItem(at: root)
	}
}

struct LinkTimeout: Error {}

/// How many of the owner's next chunks get lost.
final class ChunkDrops: Sendable {
	private let remaining = Mutex(0)

	func drop(next count: Int) {
		remaining.withLock { $0 = count }
	}

	func takeOne() -> Bool {
		remaining.withLock { remaining in
			guard remaining > 0 else { return false }
			remaining -= 1
			return true
		}
	}
}
