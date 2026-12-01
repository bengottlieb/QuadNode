import Foundation

/// What one CLI process has seen of one session's transcript: the byte offset just past the last
/// entry it knew about, plus the prompts it submitted itself (so its own later writes never count
/// as foreign, even when a turn ends without a Stop hook, e.g. after an interrupt).
public struct GuardRecord: Sendable, Hashable, Codable {
	public var sessionId: String
	public var pid: Int32
	/// Transcript size when last recorded; entries after it are unseen.
	public var offset: UInt64
	/// The transcript's inode then (nil if it didn't exist yet); a different file means start over.
	public var inode: UInt64?
	/// `prompt_id`s this process submitted, newest last (bounded).
	public var ownPromptIds: [String]
	/// The prompt last blocked, for the send-again escape hatch.
	public var blocked: BlockedPrompt?
	/// This process resumed the stale branch a refused prompt left behind (see `StaleBranch`).
	public var loadedStaleBranch: Bool?
	/// A foreign turn was already present at Stop, even if it later falls outside the scan window.
	public var sawForeignTurn: Bool?
	public var updatedAt: Date

	public struct BlockedPrompt: Sendable, Hashable, Codable {
		public var hash: String
		public var at: Date
	}

	static let ownPromptLimit = 50

	public init(sessionId: String, pid: Int32, snapshot: TranscriptSnapshot?, now: Date) {
		self.sessionId = sessionId
		self.pid = pid
		offset = snapshot?.size ?? 0
		inode = snapshot?.inode
		ownPromptIds = []
		blocked = nil
		updatedAt = now
	}

	/// Marks everything up to the transcript's current end as seen.
	mutating func advance(to snapshot: TranscriptSnapshot?, now: Date) {
		offset = snapshot?.size ?? 0
		inode = snapshot?.inode
		blocked = nil
		loadedStaleBranch = nil
		sawForeignTurn = nil
		updatedAt = now
	}

	mutating func addOwnPrompt(_ promptId: String?) {
		guard let promptId, !ownPromptIds.contains(promptId) else { return }
		ownPromptIds.append(promptId)
		if ownPromptIds.count > Self.ownPromptLimit { ownPromptIds.removeFirst(ownPromptIds.count - Self.ownPromptLimit) }
	}

	/// Whether the recorded offset still describes this file (same inode, not truncated).
	func matches(_ snapshot: TranscriptSnapshot?) -> Bool {
		guard let snapshot else { return inode == nil && offset == 0 }
		return (inode == nil || inode == snapshot.inode) && snapshot.size >= offset
	}
}

/// A cheap stable hash of a prompt (FNV-1a, 64-bit), so the state file never holds prompt text.
enum PromptHash {
	static func of(_ text: String) -> String {
		var hash: UInt64 = 0xcbf2_9ce4_8422_2325
		for byte in text.utf8 {
			hash ^= UInt64(byte)
			hash = hash &* 0x0000_0100_0000_01b3
		}
		return String(hash, radix: 16)
	}
}
