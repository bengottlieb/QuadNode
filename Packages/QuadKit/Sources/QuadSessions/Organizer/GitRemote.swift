import Foundation

/// Reads a repository's remote from its `.git/config` and normalizes remote URLs, so the common spellings of one
/// repository compare equal across Macs. Text only: no git subprocess.
enum GitRemote {
	/// `https://user@github.com:443/Owner/Repo.git/`, `git@github.com:owner/repo.git` and `ssh://git@github.com/owner/repo`
	/// all give `github.com/owner/repo`: no scheme, credentials, port, trailing `.git` or slashes, lowercased.
	/// nil for a local path, a `file:` URL or anything without both a host and a path.
	static func normalized(_ url: String) -> String? {
		let text = url.trimmingCharacters(in: .whitespacesAndNewlines)
		let isLocal = ["/", ".", "~", "\\"].contains { text.hasPrefix($0) } || text.lowercased().hasPrefix("file:")
		guard !text.isEmpty, !isLocal, !text.contains(where: \.isWhitespace) else { return nil }
		let host: Substring
		var path: Substring
		if let scheme = text.range(of: "://") {
			let rest = text[scheme.upperBound...]
			let slash = rest.firstIndex(of: "/") ?? rest.endIndex
			let authority = rest[..<slash].split(separator: "@", omittingEmptySubsequences: false).last ?? ""
			host = authority.split(separator: ":", maxSplits: 1, omittingEmptySubsequences: false).first ?? ""
			path = rest[slash...]
		} else {
			// scp-like `[user@]host:path`; a colon after a slash would make it a relative path.
			guard let colon = text.firstIndex(of: ":"), !text[..<colon].contains("/") else { return nil }
			host = text[..<colon].split(separator: "@", omittingEmptySubsequences: false).last ?? ""
			path = text[text.index(after: colon)...]
		}
		path = trimmingSlashes(path)
		if path.lowercased().hasSuffix(".git") { path = trimmingSlashes(path.dropLast(4)) }
		guard !host.isEmpty, !path.isEmpty else { return nil }
		return (host + "/" + path).lowercased()
	}

	/// The normalized remote of a config file's text: `origin` first, then the other remotes in file order; the first
	/// that normalizes wins.
	static func remote(inConfig text: String) -> String? {
		let remotes = remotes(inConfig: text)
		let ordered = remotes.filter { $0.name == "origin" } + remotes.filter { $0.name != "origin" }
		return ordered.lazy.compactMap { normalized($0.url) }.first
	}

	/// Every `[remote "<name>"]` section's `url`, in file order (section and key names are case-insensitive in git).
	static func remotes(inConfig text: String) -> [(name: String, url: String)] {
		var remotes: [(name: String, url: String)] = []
		var section: String?
		for rawLine in text.split(whereSeparator: \.isNewline) {
			let line = rawLine.trimmingCharacters(in: .whitespaces)
			if line.hasPrefix("[") {
				section = remoteName(inHeader: line)
				continue
			}
			guard let name = section, let equals = line.firstIndex(of: "="), line[..<equals].trimmingCharacters(in: .whitespaces).lowercased() == "url" else { continue }
			let value = line[line.index(after: equals)...].trimmingCharacters(in: .whitespaces)
			remotes.append((name, unquoted(value)))
		}
		return remotes
	}

	/// `origin` for `[remote "origin"]`; nil for any other section.
	private static func remoteName(inHeader line: String) -> String? {
		guard line.lowercased().hasPrefix("[remote"), let open = line.firstIndex(of: "\""), let close = line.lastIndex(of: "\""), open < close else { return nil }
		return String(line[line.index(after: open)..<close])
	}

	private static func unquoted(_ value: String) -> String {
		guard value.count >= 2, value.hasPrefix("\""), value.hasSuffix("\"") else { return value }
		return String(value.dropFirst().dropLast())
	}

	private static func trimmingSlashes(_ text: Substring) -> Substring {
		var result = text
		while result.hasPrefix("/") { result = result.dropFirst() }
		while result.hasSuffix("/") { result = result.dropLast() }
		return result
	}
}
