import Foundation
import QuadLink
import QuadModels
import QuadSessions

#if os(macOS)
	/// This node receiving a session from another Mac (docs/protocol.md §9): its own copy (only the bytes after it
	/// move), the temporary file, installing into the folder the user confirmed (`moveDestinations`), and continuing it
	/// here as a hosted session, selected.
	extension Workspace {
		/// This Mac's listed transcript of the session (also one the listing leaves out because another Mac's row replaces it).
		func localTranscript(of sessionID: String) -> SessionSummary? {
			allSessions.first { $0.provider == .claude && $0.id == sessionID && $0.fileURL != nil }
		}

		func existingMoveCopy(of sessionID: String) async -> SessionMoveCopy? {
			guard let file = localTranscript(of: sessionID)?.fileURL else { return nil }
			return await BlockingIO.run {
				guard let size = (try? FileManager.default.attributesOfItem(atPath: file.path)[.size] as? NSNumber)?.uint64Value, let sha256 = try? TranscriptHash.sha256(of: file, first: size) else { return nil }
				return SessionMoveCopy(size: size, sha256: sha256)
			}
		}

		func openMoveSink(for move: IncomingMove, existing: SessionMoveCopy?) async throws -> MovedTranscriptPart {
			guard let files = moveFiles else { throw MovedTranscriptWriter.Failure.couldNotWrite }
			let url = MovedTranscriptWriter.movesDirectory(in: files.nodeDirectory).appending(path: "\(move.moveID.uuidString).part")
			// The link found this Mac's copy when it asked; without one the transcript is created new (never over a file).
			moveDestinations[move.moveID]?.existingCopy = existing
			if existing == nil { moveDestinations[move.moveID]?.existingFile = nil }
			let existingFile = moveDestinations[move.moveID]?.existingFile
			if existing != nil, existingFile == nil { throw MovedTranscriptWriter.Failure.changed }
			let size = existing?.size ?? 0
			return try await BlockingIO.run { Result { try MovedTranscriptPart(at: url, existing: existingFile, existingSize: size) } }.get()
		}

		/// Installs the verified transcript where the user confirmed: appended onto this Mac's copy, or created in the
		/// projects folder of the chosen folder (`ProjectFolder.encodedName`), recording where it continues
		/// (`SessionMetadata.movedIn`). Either way any moved mark of the session here goes: this node continues it again.
		func installMove(_ move: IncomingMove, from part: MovedTranscriptPart) async throws {
			guard let files = moveFiles, let destination = moveDestinations[move.moveID] else { throw MovedTranscriptWriter.Failure.couldNotWrite }
			let source = part.url
			if let existingFile = destination.existingFile {
				guard let existing = destination.existingCopy else { throw MovedTranscriptWriter.Failure.changed }
				try await BlockingIO.run { Result { try MovedTranscriptWriter.append(source, onto: existingFile, expecting: existing) } }.get()
			} else {
				let target = files.projectsDirectory.appending(path: ProjectFolder.encodedName(for: destination.folderPath)).appending(path: "\(move.sessionID).jsonl")
				try await BlockingIO.run { Result { try MovedTranscriptWriter.install(source, at: target) } }.get()
				let from = nodeLink?.remoteNodes[move.ownerNodeID]?.snapshot.node.name ?? ""
				metadata.setMovedIn(SessionMetadata.MovedIn(fromNodeID: move.ownerNodeID, fromNodeName: from, workingDirectory: destination.folderPath), for: move.sessionID)
			}
			moveDestinations[move.moveID] = nil
			await clearAnyMovedMark(for: move.sessionID)
		}

		/// Lists the installed session and continues it in a new hosted session, selected; a failure shows like any
		/// Resume's, and Resume Here can try again.
		func resumeMovedSession(_ move: IncomingMove) async {
			await refresh()
			guard let session = sessions.first(where: { $0.id == move.sessionID && !$0.isRemote }) else { return }
			selection = .session(session.id)
			await open(session, fork: false)
		}
	}
#endif
