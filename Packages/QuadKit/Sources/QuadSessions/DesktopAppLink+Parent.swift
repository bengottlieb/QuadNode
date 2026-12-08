import Foundation

public extension DesktopAppLink {
	/// Each CLI session started from another session in the desktop app (`spawnedFrom`), mapped to that parent's CLI
	/// session id. Left out when its records name no parent, a parent the index doesn't know, itself, or disagreeing parents.
	static func parentIDs(index: Index) -> [String: String] {
		var cliIdByDesktopId: [String: String] = [:]
		for (cli, sessions) in index {
			for session in sessions { cliIdByDesktopId[session.desktopId] = cli }
		}
		var result: [String: String] = [:]
		for (cli, sessions) in index {
			let parents = Set(sessions.compactMap { $0.parentDesktopId.flatMap { cliIdByDesktopId[$0] } })
			if parents.count == 1, let parent = parents.first, parent != cli { result[cli] = parent }
		}
		return result
	}
}
