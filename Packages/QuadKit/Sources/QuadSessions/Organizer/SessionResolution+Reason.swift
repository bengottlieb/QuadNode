import Foundation
import QuadModels

/// Why a session is unresolved, in one short line: the context menu's first line and the mark's accessibility label.
extension SessionResolution {
	/// "Unresolved: still running", "Unresolved: background task running", "Unresolved: waiting for you mid-turn",
	/// "Unresolved: uncommitted changes in QuadNode", "Unresolved: still running, 2 unpushed commits in QuadNode"; nil
	/// when resolved. `project` names the working copy (left out when nil or empty).
	public func reason(in project: String?) -> String? {
		var reasons: [String] = []
		if let activity { reasons.append(activity.phrase) }
		if let changes = changes?.summary {
			let pending = changes.prefix(1).lowercased() + changes.dropFirst()
			reasons.append(project.map { $0.isEmpty ? pending : "\(pending) in \($0)" } ?? pending)
		}
		return reasons.isEmpty ? nil : "Unresolved: " + reasons.joined(separator: ", ")
	}
}

extension SessionResolution.Activity {
	/// "still running", "background task running", "waiting for you mid-turn".
	var phrase: String {
		switch self {
		case .turn: "still running"
		case .backgroundWork: "background task running"
		case .waitingMidTurn: "waiting for you mid-turn"
		}
	}

	/// The explanation's sentence: "this session is still running a turn." and the like.
	var sentence: String {
		switch self {
		case .turn: "this session is still running a turn."
		case .backgroundWork: "this session still has background work running."
		case .waitingMidTurn: "this session is waiting for you mid-turn."
		}
	}
}
