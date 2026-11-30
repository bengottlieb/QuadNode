import Foundation
import QuadModels
@testable import QuadSessions

/// Summaries for the organizer tests, `minutes` before a fixed `now`.
enum Sample {
	static let now = Date(timeIntervalSince1970: 1_800_000_000)

	static func session(_ id: String, cwd: String? = "/r/App", branch: String? = nil, minutes: Double = 0, title: String? = nil, cost: Double? = nil, owner: String? = nil, ask: String? = nil) -> SessionSummary {
		SessionSummary(id: id, fileURL: URL(filePath: "/dev/null"), cwd: cwd, title: title, modified: now - minutes * 60, owner: owner.map { live(id, status: $0) }, gitBranch: branch, costUSD: cost, pendingAsk: ask)
	}

	/// `status: ""` leaves the field out.
	static func live(_ id: String, status: String) -> LiveSessionRecord {
		let field = status.isEmpty ? "" : #","status":"\#(status)""#
		return try! JSONLines.decode(LiveSessionRecord.self, from: #"{"pid":1,"sessionId":"\#(id)"\#(field)}"#)
	}

	/// Projects by cwd prefix: `/r/<name>` is a repo, `/tmp` scratch, anything else a folder.
	static func project(_ session: SessionSummary) -> ProjectKey {
		guard let cwd = session.cwd else { return .unknown }
		if cwd.hasPrefix("/tmp") { return .scratch }
		if cwd.hasPrefix("/r/") { return .repo("/r/" + cwd.split(separator: "/")[1]) }
		return .folder(cwd)
	}
}
