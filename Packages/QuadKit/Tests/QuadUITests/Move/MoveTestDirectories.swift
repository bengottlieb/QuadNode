import Foundation
import QuadSessions
@testable import QuadUI

/// Temporary node, projects and guard folders for a workspace that moves sessions; never the real ones.
@MainActor struct MoveTestDirectories {
	let root = FileManager.default.temporaryDirectory.appending(path: "WorkspaceMoveTests-\(UUID().uuidString)", directoryHint: .isDirectory)
	var node: URL { root.appending(path: "node", directoryHint: .isDirectory) }
	var projects: URL { root.appending(path: "projects", directoryHint: .isDirectory) }
	var guardFolder: URL { root.appending(path: "guard", directoryHint: .isDirectory) }

	func enable(_ workspace: Workspace) {
		workspace.enableMoves(nodeDirectory: node, projectsDirectory: projects, guardDirectory: guardFolder)
	}

	func remove() { try? FileManager.default.removeItem(at: root) }
}
