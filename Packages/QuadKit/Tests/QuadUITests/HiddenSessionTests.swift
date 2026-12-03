import Foundation
import Testing
import QuadModels
import QuadSessions
@testable import QuadUI

/// Hiding a session in QuadNode, and which sessions may be deleted.
@MainActor struct HiddenSessionTests {
	private func session(_ id: String, ask: String? = nil) -> SessionSummary {
		SessionSummary(id: id, fileURL: URL(filePath: "/dev/null"), modified: .now, pendingAsk: ask)
	}

	@Test func hidingTakesEffectAtOnce() {
		let workspace = Workspace(store: DemoSessionStore())
		let asking = session("ask", ask: "Deploy?")
		workspace.allSessions = [asking, session("other")]
		workspace.updateVisibleSessions()
		#expect(workspace.filtered(SessionFilter(collection: .needsYou)).map(\.id) == ["ask"])
		#expect(workspace.dockConstellation.badge == "1")

		workspace.toggleHidden(asking)
		#expect(workspace.filtered(SessionFilter(collection: .needsYou)).isEmpty)
		#expect(workspace.filtered(SessionFilter(collection: .active)).map(\.id) == ["other"])
		#expect(workspace.filtered(SessionFilter(collection: .hidden)).map(\.id) == ["ask"])
		#expect(workspace.board().sessions(.needsYou).isEmpty)
		#expect(workspace.dockConstellation.badge == nil)

		workspace.toggleHidden(asking)
		#expect(workspace.dockConstellation.badge == "1")
		#expect(workspace.filtered(SessionFilter(collection: .hidden)).isEmpty)
	}

	@Test func onlyUnownedTranscriptsCanBeDeleted() throws {
		let workspace = Workspace(store: DemoSessionStore())
		#expect(workspace.canDelete(session("a")))
		#expect(!workspace.canDelete(SessionSummary(codexID: "c", modified: .now)))
		var owned = session("b")
		owned.owner = try JSONLines.decode(LiveSessionRecord.self, from: #"{"pid":1,"sessionId":"b","status":"idle"}"#)
		#expect(!workspace.canDelete(owned))
	}
}
