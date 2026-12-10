import Foundation
import QuadSessions

extension SessionTree {
	/// Every collapsible row the sidebar shows: the projects.
	var disclosureIDs: Set<String> { Set(projects.map(\.id)) }

	/// Every session in the tree (pinned ones included), for the flat list.
	var listedSessions: [SessionSummary] { projects.flatMap(\.sessions) }
}

extension SessionTree.Project {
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
