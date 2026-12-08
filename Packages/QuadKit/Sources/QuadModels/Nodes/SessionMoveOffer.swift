import Foundation

/// The owner's answer to `prepare` (docs/protocol.md §9): whether the session can move now, and what the receiver
/// shows before the user confirms (size, branch, uncommitted changes, where it ran).
public struct SessionMoveOffer: Sendable, Hashable {
	/// Whether the owner would move it now, or why not (the owner's own wording).
	public var availability: SessionTakeOver
	/// The transcript's size in bytes now.
	public var size: UInt64
	/// The branch the owner's checkout is on (`NodeSession.gitBranch`).
	public var gitBranch: String?
	public var uncommittedChanges: UncommittedChanges
	/// The session's working directory on the owner.
	public var workingDirectory: String?
	/// The root of the owner's checkout (`NodeProject.path`).
	public var projectRoot: String?
	/// When `prepare` named a size: the SHA-256 (lowercase hex) of the owner's first that many bytes, nil when its file
	/// is shorter or no size was named.
	public var prefixSHA256: String?

	public init(availability: SessionTakeOver, size: UInt64, gitBranch: String? = nil, uncommittedChanges: UncommittedChanges = .unknown, workingDirectory: String? = nil, projectRoot: String? = nil, prefixSHA256: String? = nil) {
		self.availability = availability
		self.size = size
		self.gitBranch = gitBranch
		self.uncommittedChanges = uncommittedChanges
		self.workingDirectory = workingDirectory
		self.projectRoot = projectRoot
		self.prefixSHA256 = prefixSHA256
	}
}

extension SessionMoveOffer: Codable {
	private enum CodingKeys: String, CodingKey {
		case availability, size, gitBranch, uncommittedChanges, workingDirectory, projectRoot, prefixSHA256
	}

	/// Tolerant: nothing is required. An availability that can't be read (missing, or a status this version doesn't
	/// know) reads as blocked with no reason, so nothing moves on a misread offer; a missing size is 0 and missing
	/// uncommitted changes are unknown.
	public init(from decoder: Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		func value<T: Decodable>(_ key: CodingKeys) -> T? { try? container.decode(T.self, forKey: key) }
		availability = value(.availability) ?? .blocked(reason: "")
		size = value(.size) ?? 0
		gitBranch = value(.gitBranch)
		uncommittedChanges = value(.uncommittedChanges) ?? .unknown
		workingDirectory = value(.workingDirectory)
		projectRoot = value(.projectRoot)
		prefixSHA256 = value(.prefixSHA256)
	}
}

/// What `git status` said about a checkout: clean, how many paths changed, or it couldn't tell (no git, a timeout, not
/// a repository). Unknown also warns.
public enum UncommittedChanges: Sendable, Hashable {
	case clean
	case dirty(count: Int)
	case unknown
}

extension UncommittedChanges: Codable {
	private enum CodingKeys: String, CodingKey {
		case state, count
	}

	/// Tolerant: a missing or unknown state reads as `.unknown`; a dirty one without a count has 0.
	public init(from decoder: Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		switch try? container.decode(String.self, forKey: .state) {
		case "clean": self = .clean
		case "dirty": self = .dirty(count: (try? container.decode(Int.self, forKey: .count)) ?? 0)
		default: self = .unknown
		}
	}

	public func encode(to encoder: Encoder) throws {
		var container = encoder.container(keyedBy: CodingKeys.self)
		switch self {
		case .clean: try container.encode("clean", forKey: .state)
		case .dirty(let count):
			try container.encode("dirty", forKey: .state)
			try container.encode(count, forKey: .count)
		case .unknown: try container.encode("unknown", forKey: .state)
		}
	}
}
