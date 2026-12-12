import Foundation

/// One process as seen by the process inspector (libproc on macOS); plain data so classification is testable.
public struct ProcessSample: Sendable, Hashable {
	public let pid: Int32
	public let parentPid: Int32
	/// The executable's short name (`zsh`, `sleep`, `aihistorykit-mcp`).
	public let name: String
	public let startedAt: Date?
	/// Its argv; the inspector reads it only for shells directly under the CLI.
	public var arguments: [String]

	public init(pid: Int32, parentPid: Int32, name: String, startedAt: Date?, arguments: [String] = []) {
		self.pid = pid
		self.parentPid = parentPid
		self.name = name
		self.startedAt = startedAt
		self.arguments = arguments
	}
}

/// A direct child of a session's CLI process, with what runs beneath it.
public struct ChildProcess: Sendable, Hashable, Identifiable {
	public enum Kind: String, Sendable, Hashable {
		/// A shell the CLI started for a tool (Bash, a background shell, a hook): something is being run.
		case command
		/// A long-lived helper started with the session: MCP or language servers.
		case server
	}

	public var id: Int32 { pid }
	public let pid: Int32
	public var name: String
	public var kind: Kind
	public var startedAt: Date?
	/// Names of the processes below it, leaves last (e.g. `["xcodebuild", "swift-frontend"]`), without duplicates.
	public var descendants: [String]

	public init(pid: Int32, name: String, kind: Kind, startedAt: Date? = nil, descendants: [String] = []) {
		self.pid = pid
		self.name = name
		self.kind = kind
		self.startedAt = startedAt
		self.descendants = descendants
	}

	/// What it runs, for display: the first process below the shell, else its own name.
	public var displayName: String { descendants.first ?? name }
}

public enum ProcessTree {
	static let shells: Set<String> = ["zsh", "bash", "sh", "fish", "dash", "ksh", "tcsh"]
	/// A shell started this soon after the CLI itself is part of its startup (a SessionStart hook or an MCP server
	/// launched through a shell), not a tool command.
	public static let startupWindow: TimeInterval = 15
	/// Arguments of a shell that runs a helper, not a tool command, however late it starts: the desktop app's CLI starts
	/// `git fsmonitor--daemon run` through `/bin/sh` the first time it needs git, and it lives as long as the CLI.
	static let helperArguments: Set<String> = ["fsmonitor--daemon"]

	/// The direct children of `root` in `samples`, classified. Tool commands run in a shell the CLI starts (Bash runs
	/// `zsh -c …`); anything else (MCP servers, `sourcekit-lsp`, a shell running a helper, ...) is a server.
	public static func children(of root: Int32, rootStartedAt: Date?, in samples: [ProcessSample]) -> [ChildProcess] {
		let byParent = Dictionary(grouping: samples, by: \.parentPid)
		return (byParent[root] ?? []).sorted { $0.pid < $1.pid }.map { sample in
			let isStartup = both(sample.startedAt, rootStartedAt).map { $0.timeIntervalSince($1) < startupWindow } ?? false
			let isHelper = sample.arguments.contains { helperArguments.contains($0) }
			let kind: ChildProcess.Kind = shells.contains(sample.name) && !isStartup && !isHelper ? .command : .server
			return ChildProcess(pid: sample.pid, name: sample.name, kind: kind, startedAt: sample.startedAt, descendants: descendantNames(of: sample.pid, byParent: byParent))
		}
	}

	/// Breadth first, skipping nested shells and repeats; at most a handful of names.
	static func descendantNames(of pid: Int32, byParent: [Int32: [ProcessSample]]) -> [String] {
		var names: [String] = []
		var queue = byParent[pid] ?? []
		var visited: Set<Int32> = [pid]
		while !queue.isEmpty, names.count < 5 {
			let next = queue.removeFirst()
			guard visited.insert(next.pid).inserted else { continue }
			if !shells.contains(next.name), !names.contains(next.name) { names.append(next.name) }
			queue += byParent[next.pid] ?? []
		}
		return names
	}
}

private func both<A, B>(_ a: A?, _ b: B?) -> (A, B)? {
	guard let a, let b else { return nil }
	return (a, b)
}
