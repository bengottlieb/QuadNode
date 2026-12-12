import Foundation

extension SessionLiveState {
	/// A hosted session whose last prompt the session guard refused because another app continued the session since
	/// QuadNode loaded it (docs/protocol.md §4, §7): the refused prompt, so the follower can offer it again, and that app
	/// (a `SessionProcessStatus.App` raw value, as `NodeSession.ownerApp`) while it still has the session open. A
	/// `reload` command catches the hosted session up.
	public struct ContinuedElsewhere: Sendable, Hashable, Codable {
		/// The refused prompt's text; empty when it couldn't be taken back, or was too long to send.
		public var prompt: String
		public var app: String?

		public init(prompt: String, app: String? = nil) {
			self.prompt = prompt
			self.app = app
		}

		/// Tolerant: a missing or unreadable prompt reads as empty, an app as nil.
		public init(from decoder: Decoder) throws {
			let container = try decoder.container(keyedBy: CodingKeys.self)
			prompt = (try? container.decode(String.self, forKey: .prompt)) ?? ""
			app = try? container.decode(String.self, forKey: .app)
		}
	}
}
