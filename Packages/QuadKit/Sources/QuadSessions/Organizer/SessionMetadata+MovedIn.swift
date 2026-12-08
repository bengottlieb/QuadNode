import Foundation

extension SessionMetadata {
	/// A session moved here from another Mac (docs/protocol.md §9), in organizer.json.
	public struct MovedIn: Sendable, Hashable, Codable {
		public var fromNodeID: String
		public var fromNodeName: String
		/// The folder the session continues in on this Mac.
		public var workingDirectory: String
		public var movedAt: Date

		public init(fromNodeID: String, fromNodeName: String, workingDirectory: String, movedAt: Date = .now) {
			self.fromNodeID = fromNodeID
			self.fromNodeName = fromNodeName
			self.workingDirectory = workingDirectory
			self.movedAt = movedAt
		}
	}
}
