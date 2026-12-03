import Foundation
import QuadModels

/// What the user attached to a session in QuadNode (kept in QuadNode's own file, never in the transcript).
public struct SessionMetadata: Sendable, Hashable, Codable {
	public var tags: Set<String>
	public var isDone: Bool
	public var isPinned: Bool
	/// Hidden in QuadNode: left out of Active and never counted as needing you for an unanswered ask. QuadNode's own flag,
	/// separate from the desktop app's archive (`SessionSummary.isArchived`).
	public var isHidden: Bool
	/// When it was last marked done; nil while not done.
	public var doneAt: Date?
	/// How this session's transcript is shown; nil follows the default transcript view setting.
	public var transcriptMode: TranscriptMode?

	public init(tags: Set<String> = [], isDone: Bool = false, isPinned: Bool = false, isHidden: Bool = false, doneAt: Date? = nil, transcriptMode: TranscriptMode? = nil) {
		self.tags = tags
		self.isDone = isDone
		self.isPinned = isPinned
		self.isHidden = isHidden
		self.doneAt = doneAt
		self.transcriptMode = transcriptMode
	}

	/// Nothing set: not worth storing.
	public var isEmpty: Bool { tags.isEmpty && !isDone && !isPinned && !isHidden && transcriptMode == nil }

	private enum CodingKeys: String, CodingKey {
		case tags, isDone, isPinned, isHidden, doneAt, transcriptMode
	}

	/// Tolerant: missing or mistyped fields take their defaults.
	public init(from decoder: Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		tags = (try? container.decode(Set<String>.self, forKey: .tags)) ?? []
		isDone = (try? container.decode(Bool.self, forKey: .isDone)) ?? false
		isPinned = (try? container.decode(Bool.self, forKey: .isPinned)) ?? false
		isHidden = (try? container.decode(Bool.self, forKey: .isHidden)) ?? false
		doneAt = try? container.decode(Date.self, forKey: .doneAt)
		transcriptMode = try? container.decode(TranscriptMode.self, forKey: .transcriptMode)
	}
}
