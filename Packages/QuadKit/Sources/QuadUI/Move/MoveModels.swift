import Foundation
import QuadLink
import QuadModels

/// A session this node is moving or moved to another Mac, as its moved mark says (docs/protocol.md §9).
public struct MovedAway: Sendable, Hashable {
	public var moveID: UUID
	public var nodeID: String
	/// The other Mac's name when it was marked ("" when unknown).
	public var nodeName: String
	public var state: SessionMoveMark.State

	public init(moveID: UUID, nodeID: String, nodeName: String, state: SessionMoveMark.State) {
		self.moveID = moveID
		self.nodeID = nodeID
		self.nodeName = nodeName
		self.state = state
	}

	/// This node gave the session up (committed or moved): it doesn't continue it until it's reclaimed.
	public var isGivenUp: Bool { state != .pending }

	/// The other Mac's name for display.
	public var displayName: String { nodeName.isEmpty ? "another Mac" : nodeName }
}

/// Where moving sessions reads and writes (`Workspace.enableMoves`): the node folder (`Moves/`), the CLI's projects
/// folder, and the session guard's folder (moved marks).
struct MoveFiles: Sendable {
	var nodeDirectory: URL
	var projectsDirectory: URL
	var guardDirectory: URL
}

/// Where an incoming move continues on this Mac.
public struct MoveDestination: Sendable, Hashable {
	/// The folder the session continues in here.
	public var folder: URL
	/// This Mac's copy of the transcript, when it has one: the new bytes are appended to it, so the folder is its own.
	public var existingFile: URL?
	/// The branch this Mac's checkout of that folder is on, for the warning.
	public var branch: String?
	/// This Mac's copy as the link found it when the move started (size and SHA-256), checked again before appending.
	var existingCopy: SessionMoveCopy?

	/// The folder's path without a trailing slash, as the CLI's cwd (and its projects folder name) has it.
	public var folderPath: String {
		let path = folder.path(percentEncoded: false)
		return path.count > 1 && path.hasSuffix("/") ? String(path.dropLast()) : path
	}

	public init(folder: URL, existingFile: URL? = nil, branch: String? = nil) {
		self.folder = folder
		self.existingFile = existingFile
		self.branch = branch
	}
}

/// The Move to This Mac sheet: the session on another Mac (or, reclaiming, the Mac it moved to), the move once asked
/// for, and the folder it would continue in here.
public struct MoveRequest: Identifiable, Hashable {
	public let key: TranscriptFollowKey
	/// The name of the Mac that has the session now.
	public let nodeName: String
	public let title: String
	/// The session's project as that Mac publishes it (identity and root), to find this Mac's checkout; nil when unknown.
	public let project: NodeProject?
	public var moveID: UUID?
	public var destination: MoveDestination?
	/// Why no folder is chosen (no checkout here, or a chosen folder isn't one).
	public var folderProblem: String?

	public init(key: TranscriptFollowKey, nodeName: String, title: String, project: NodeProject?) {
		self.key = key
		self.nodeName = nodeName
		self.title = title
		self.project = project
	}

	public var id: TranscriptFollowKey { key }
}
