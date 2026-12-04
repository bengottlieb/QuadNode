import Foundation

/// A project independent of where it is checked out, so the same repository on two Macs groups together.
///
/// Encoded as its `id`, a single string:
/// - `remote:<host>/<path>`: a git remote, normalized (`remote:github.com/owner/repo`).
/// - `folder:<name>`: a folder (or a repository without a usable remote) by its folder name, case preserved.
/// - `scratch`: the shared group of sessions in temporary directories.
///
/// The value after the prefix is percent-encoded except for ASCII letters, digits and `-._~/`, so the id is plain ASCII
/// (usable as a dictionary key and a CloudKit record name). An id with an unknown prefix decodes as `.other` and keeps
/// its text, so a newer node's identities survive.
public enum ProjectIdentity: Sendable, Hashable, Identifiable {
	/// A normalized git remote: lowercase `host/path`, no scheme, credentials, port or `.git`.
	case remote(String)
	case folder(String)
	case scratch
	/// An id this version doesn't know, kept as is.
	case other(String)

	private static let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-._~/")

	public var id: String {
		switch self {
		case .remote(let value): "remote:" + Self.escaped(value)
		case .folder(let name): "folder:" + Self.escaped(name)
		case .scratch: "scratch"
		case .other(let id): id
		}
	}

	/// Parses an `id`; never fails.
	public init(id: String) {
		if id == "scratch" { self = .scratch; return }
		guard let colon = id.firstIndex(of: ":") else { self = .other(id); return }
		let value = String(id[id.index(after: colon)...])
		let unescaped = value.removingPercentEncoding ?? value
		switch id[..<colon] {
		case "remote": self = .remote(unescaped)
		case "folder": self = .folder(unescaped)
		default: self = .other(id)
		}
	}

	private static func escaped(_ value: String) -> String {
		value.addingPercentEncoding(withAllowedCharacters: allowed) ?? value
	}
}

extension ProjectIdentity: Codable {
	public init(from decoder: Decoder) throws {
		self.init(id: try decoder.singleValueContainer().decode(String.self))
	}

	public func encode(to encoder: Encoder) throws {
		var container = encoder.singleValueContainer()
		try container.encode(id)
	}
}
