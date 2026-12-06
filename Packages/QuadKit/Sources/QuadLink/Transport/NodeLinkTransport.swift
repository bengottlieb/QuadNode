import Foundation
import Nearby
import QuadModels

/// The part of `NearbySession` that `NodeLink` uses, so tests can drive the link with a fake that emits `NearbyEvent`s.
/// (Nearby's own transport injection is internal to that package, and starting a real session outside an app bundle
/// fails its `NSBonjourServices` check.)
public protocol NodeLinkTransport: AnyObject, Sendable {
	/// A fresh subscription to the transport's events.
	func events() -> AsyncStream<NearbyEvent>
	func start() async throws
	func stop() async
	func send<Message: NearbyMessage>(_ message: Message, to peer: NearbyPeer) async throws
}

extension NearbySession: NodeLinkTransport {}

public extension NodeLink {
	/// The Bonjour service type; the app's Info.plist lists `_quadnode._tcp` in `NSBonjourServices`.
	static let serviceType = "quadnode"

	/// A Nearby session over TLS with `key`, advertising and browsing for the same service on every node. Bonjour shows
	/// only the Mac's name and Nearby's installation id; snapshots travel inside the encrypted connection.
	static func nearbyTransport(key: Data, node: NodeInfo) -> any NodeLinkTransport {
		let name = node.name.isEmpty ? "QuadNode" : node.name
		let session = NearbySession(configuration: NearbyConfiguration(serviceType: serviceType, peerDisplayName: name, sharedKey: key))
		session.register(NodeSnapshotMessage.self)
		session.register(TranscriptFollowMessage.self)
		session.register(TranscriptChunkMessage.self)
		session.register(TranscriptUnavailableMessage.self)
		session.register(SessionLiveStateMessage.self)
		session.register(SessionCommandMessage.self)
		session.register(SessionCommandResultMessage.self)
		return session
	}
}
