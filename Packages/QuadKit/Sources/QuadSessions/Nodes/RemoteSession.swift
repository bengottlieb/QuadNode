import Foundation
import QuadModels

/// A session another node published, as this node lists it (`SessionSummary.remote`). Only ever looked at here: its
/// transcript, processes and desktop app records stay on that node.
public struct RemoteSession: Sendable, Hashable {
	/// The node it's on.
	public var node: NodeInfo
	/// A live Nearby connection to that node is open (its badge dims without one; follows and control route by it).
	public var isConnected: Bool
	/// `session`'s status is current: the node is connected, or was heard from recently by either path and isn't asleep
	/// (`RemoteNode.isStatusCurrent(cloudFreshness:now:)`); otherwise it's only the last one known.
	public var isStatusCurrent: Bool
	/// When this node last received that node's snapshot (`RemoteNode.receivedAt`).
	public var receivedAt: Date
	/// The session and its status as that node published it.
	public var session: NodeSession
	/// Its project as that node names it.
	public var project: NodeProject
	/// That node's power as it last published it (`NodeSnapshot.power`).
	public var power: NodePower?
	/// That node's load as it last published it (`NodeSnapshot.load`).
	public var load: NodeLoad?

	public init(node: NodeInfo, isConnected: Bool, receivedAt: Date, session: NodeSession, project: NodeProject, power: NodePower? = nil, load: NodeLoad? = nil, isStatusCurrent: Bool? = nil) {
		self.node = node
		self.isConnected = isConnected
		self.isStatusCurrent = isStatusCurrent ?? isConnected
		self.receivedAt = receivedAt
		self.session = session
		self.project = project
		self.power = power
		self.load = load
	}

	public var nodeName: String { node.name.isEmpty ? "Unnamed Mac" : node.name }

	/// The provider running it on that node; nil for one this version doesn't know (`session.provider` keeps its name).
	public var agent: SessionProvider? {
		SessionProvider(rawValue: session.provider).flatMap { $0 == .remote ? nil : $0 }
	}

	/// `node:<node id>:<that node's session id>`: never a local session's id (those are CLI ids or `codex:` ids), and
	/// distinct for the same transcript on two nodes.
	public static func listingID(nodeID: String, sessionID: String) -> String {
		"node:\(nodeID):\(sessionID)"
	}
}

public extension SessionSummary {
	/// A remote session as a listed summary: its id prefixed (`RemoteSession.listingID`), its CLI id as `rawID`, provider
	/// `.remote`. No cwd, file, owner or pending ask, so nothing local reads or acts on it; those stay in `remote`.
	init(remote: RemoteSession) {
		id = RemoteSession.listingID(nodeID: remote.node.id, sessionID: remote.session.id)
		rawID = remote.session.rawID
		provider = .remote
		fileURL = nil
		title = remote.session.title
		lastPrompt = remote.session.lastPrompt
		modified = remote.session.modified
		gitBranch = remote.session.gitBranch
		costUSD = remote.session.costUSD
		isAutomation = remote.session.isAutomation
		parentID = remote.session.parentID.map { RemoteSession.listingID(nodeID: remote.node.id, sessionID: $0) }
		self.remote = remote
	}
}
