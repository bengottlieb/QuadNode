import Foundation

extension NodeSession {
	/// The node a session was moved to (`NodeSession.movedTo`).
	public struct MovedTo: Sendable, Hashable {
		public var nodeID: String
		/// The node's name when it was moved, for display.
		public var nodeName: String

		public init(nodeID: String, nodeName: String) {
			self.nodeID = nodeID
			self.nodeName = nodeName
		}
	}
}

extension NodeSession.MovedTo: Codable {
	private enum CodingKeys: String, CodingKey {
		case nodeID, nodeName
	}

	/// Tolerant: the node id is required; a missing name is empty.
	public init(from decoder: Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		nodeID = try container.decode(String.self, forKey: .nodeID)
		nodeName = (try? container.decode(String.self, forKey: .nodeName)) ?? ""
	}
}
