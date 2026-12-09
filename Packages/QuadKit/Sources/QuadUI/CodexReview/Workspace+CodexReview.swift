import Foundation
import QuadSessions

#if os(macOS)
	/// Review with Codex…: which sessions offer it, and where the finished review goes.
	extension Workspace {
		/// A Claude session of this Mac's, not given up to another Mac, whose folder is in a git working copy; nil otherwise
		/// (OpenAI sessions, other Macs' sessions, non-git folders), which hides the item.
		func codexReviewSubject(for session: SessionSummary) -> CodexReviewSubject? {
			guard session.provider == .claude, !session.isRemote, givenUp(session) == nil, let cwd = session.cwd, workingCopies[cwd] != nil else { return nil }
			return CodexReviewSubject(title: session.displayTitle, folder: cwd, sessionID: session.id, hostedID: hostedSession(for: session)?.id)
		}

		/// A hosted session by its stored session when that's listed, else by its own folder.
		func codexReviewSubject(for hosted: HostedSession) -> CodexReviewSubject? {
			if let session = sessions.first(where: { $0.provider == .claude && $0.id == hosted.sessionId }) {
				return codexReviewSubject(for: session).map { CodexReviewSubject(title: $0.title, folder: $0.folder, sessionID: $0.sessionID, hostedID: hosted.id) }
			}
			guard let folder = hosted.workingDirectory?.path(percentEncoded: false), workingCopies[folder] != nil else { return nil }
			return CodexReviewSubject(title: hosted.title, folder: folder, sessionID: nil, hostedID: hosted.id)
		}

		/// The Session menu's: the selected hosted session's, else the selected stored session's.
		var selectedCodexReviewSubject: CodexReviewSubject? {
			selectedHostedSession.flatMap(codexReviewSubject(for:)) ?? selectedSession.flatMap(codexReviewSubject(for:))
		}

		func reviewWithCodex(_ subject: CodexReviewSubject) {
			codexReview = CodexReviewModel(subject: subject)
		}

		/// Send to Session takes the same route as a turn-ending box's choice (`WrapUpResponder`): straight to the hosted
		/// session, else a stored session is resumed, or continued in QuadNode when another app has it and
		/// `TakeOverBlocker` allows, then sent. Nil when it can't take a prompt at all.
		func nextPromptSender(for subject: CodexReviewSubject) -> WrapUpResponder? {
			if let id = subject.hostedID, let hosted = hostedSession(id: id) { return hosted.wrapUpResponder }
			guard let id = subject.sessionID, let session = sessions.first(where: { $0.id == id }) else { return nil }
			return hostedSession(for: session)?.wrapUpResponder ?? wrapUpResponder(for: session)
		}
	}
#endif
