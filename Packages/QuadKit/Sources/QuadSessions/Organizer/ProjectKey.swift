import Foundation

/// The project a session is grouped under in the sidebar tree: a git repository (its worktrees included),
/// a plain folder, or the one shared scratch group for temporary directories.
public struct ProjectKey: Sendable, Hashable, Identifiable {
	public enum Kind: String, Sendable, Hashable {
		case repo, folder, scratch
	}

	/// The main repository root, the folder, or "" for scratch and sessions without a cwd.
	public let rootPath: String
	public let displayName: String
	public let kind: Kind

	public init(rootPath: String, displayName: String, kind: Kind) {
		self.rootPath = rootPath
		self.displayName = displayName
		self.kind = kind
	}

	public var id: String { "\(kind.rawValue):\(rootPath)" }

	/// Every session in a temporary directory.
	public static let scratch = ProjectKey(rootPath: "", displayName: "Scratch", kind: .scratch)
	/// Sessions whose transcript records no cwd.
	public static let unknown = ProjectKey(rootPath: "", displayName: "Unknown folder", kind: .folder)

	public static func repo(_ root: String) -> ProjectKey {
		ProjectKey(rootPath: root, displayName: URL(filePath: root).lastPathComponent, kind: .repo)
	}

	public static func folder(_ path: String) -> ProjectKey {
		ProjectKey(rootPath: path, displayName: URL(filePath: path).lastPathComponent, kind: .folder)
	}
}
