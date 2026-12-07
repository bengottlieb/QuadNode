import Foundation
import QuadSessions

extension SessionTree {
	/// Every collapsible row the sidebar shows: each project, and the branch groups of projects listing several branches.
	var disclosureIDs: Set<String> {
		Set(projects.flatMap { project in [project.id] + (project.listsSessionsDirectly ? [] : project.branches.map(\.id)) })
	}

	/// Every session in the tree (pinned ones included), for the flat list.
	var listedSessions: [SessionSummary] { projects.flatMap(\.branches).flatMap(\.sessions) }
}

extension SessionTree.Project {
	/// One branch only: its sessions are listed straight under the project, each row naming the branch.
	var listsSessionsDirectly: Bool { branches.count <= 1 }

	/// The sessions when `listsSessionsDirectly`.
	var directSessions: [SessionSummary] { branches.first?.sessions ?? [] }

	var symbolName: String { key.symbolName }
}

extension ProjectKey {
	var symbolName: String {
		switch kind {
		case .repo: "shippingbox"
		case .folder: "folder"
		case .scratch: "tray"
		}
	}
}
