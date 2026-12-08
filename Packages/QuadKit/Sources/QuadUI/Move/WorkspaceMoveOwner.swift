import Foundation
import QuadLink
import QuadModels
import QuadSessions

#if os(macOS)
	/// The workspace as the link's `SessionMoveOwner` (held by the link, so it holds the workspace weakly).
	@MainActor final class WorkspaceMoveOwner: SessionMoveOwner {
		weak var workspace: Workspace?

		init(workspace: Workspace) {
			self.workspace = workspace
		}

		func moveAvailability(of sessionID: String) -> SessionTakeOver? {
			workspace?.moveAvailability(of: sessionID)
		}

		func moveOffer(for sessionID: String, existingSize: UInt64?) async -> SessionMoveOffer? {
			await workspace?.moveOffer(for: sessionID, existingSize: existingSize)
		}

		func openMoveSnapshot(of sessionID: String) async throws -> any SessionMoveSnapshot {
			guard let file = workspace?.sessions.first(where: { $0.id == sessionID && !$0.isRemote })?.fileURL else { throw CocoaError(.fileNoSuchFile) }
			let snapshot = try await BlockingIO.run { Result { try TranscriptSnapshot(of: file) } }.get()
			return MoveSnapshotFile(snapshot: snapshot)
		}

		func writeMovedMark(_ mark: SessionMoveMark, for sessionID: String) async throws {
			guard let workspace else { throw CocoaError(.fileWriteUnknown) }
			try await workspace.writeMovedMark(mark, for: sessionID)
		}

		func clearMovedMark(for sessionID: String, moveID: UUID) async {
			await workspace?.clearMovedMark(for: sessionID, moveID: moveID)
		}

		/// Stops and removes the hosted session continuing it, if any, as closing it would.
		func stopHostedSession(_ sessionID: String) async {
			guard let workspace, let hosted = workspace.hostedSessions.first(where: { $0.sessionId == sessionID }) else { return }
			await workspace.close(hosted)
		}

		/// The mark is moved now (`writeMovedMark`), so the snapshot leaves it out.
		func unpublishMovedSession(_ sessionID: String) {
			workspace?.publishNodeSnapshot()
		}
	}

	/// A `TranscriptSnapshot` read off the main actor and the cooperative pool.
	struct MoveSnapshotFile: SessionMoveSnapshot {
		let snapshot: TranscriptSnapshot

		var size: UInt64 { snapshot.size }
		var sha256: String { snapshot.sha256 }

		func read(at offset: UInt64, count: Int) async throws -> Data {
			let snapshot = snapshot
			return try await BlockingIO.run { Result { try snapshot.read(at: offset, count: count) } }.get()
		}

		func sha256(ofFirst count: UInt64) async throws -> String? {
			let snapshot = snapshot
			return try await BlockingIO.run { Result { try snapshot.sha256(ofFirst: count) } }.get()
		}

		func hasGrown() async -> Bool {
			let snapshot = snapshot
			return await BlockingIO.run { snapshot.hasChanged() }
		}
	}
#endif
