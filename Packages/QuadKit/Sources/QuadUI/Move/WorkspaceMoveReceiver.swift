import Foundation
import QuadLink
import QuadModels
import QuadSessions

#if os(macOS)
	/// The workspace as the link's `SessionMoveReceiver` (held by the link, so it holds the workspace weakly).
	@MainActor final class WorkspaceMoveReceiver: SessionMoveReceiver {
		weak var workspace: Workspace?

		init(workspace: Workspace) {
			self.workspace = workspace
		}

		func existingCopy(of sessionID: String) async -> SessionMoveCopy? {
			await workspace?.existingMoveCopy(of: sessionID)
		}

		func openSink(for move: IncomingMove, existing: SessionMoveCopy?) async throws -> any SessionMoveSink {
			guard let workspace else { throw MovedTranscriptWriter.Failure.couldNotWrite }
			return try await workspace.openMoveSink(for: move, existing: existing)
		}

		func install(_ move: IncomingMove, from sink: any SessionMoveSink) async throws {
			guard let workspace, let part = sink as? MovedTranscriptPart else { throw MovedTranscriptWriter.Failure.couldNotWrite }
			try await workspace.installMove(move, from: part)
		}

		func resume(_ move: IncomingMove) async {
			await workspace?.resumeMovedSession(move)
		}

		func removeLeftoverParts() async {
			guard let nodeDirectory = workspace?.moveFiles?.nodeDirectory else { return }
			await BlockingIO.run { MovedTranscriptWriter.removeLeftovers(in: MovedTranscriptWriter.movesDirectory(in: nodeDirectory)) }
		}
	}

	extension MovedTranscriptPart: SessionMoveSink {}
#endif
