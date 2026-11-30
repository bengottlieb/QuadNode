import Foundation
import QuadModels
import QuadSessions
#if os(macOS)
import QuadDriver
#endif

#if os(macOS)
	extension Workspace {
		/// Starts a new session in `folder` and selects it.
		public func startSession(in folder: URL) {
			let chat = ChatModel(workingDirectory: folder)
			launch(chat, CLIConfiguration.fromSettings(workingDirectory: folder))
		}

		/// Continues a stored session in QuadNode: in place (`fork == false`) or as a new forked session.
		/// Its transcript so far is shown above the new turns.
		public func resume(_ session: SessionSummary, fork: Bool) async {
			guard canContinue(session) else { return }
			let entries = (try? await store.entries(for: session)) ?? []
			let history = await ChatFold.build(sessionId: session.id, entries: entries)
			let folder = URL(filePath: session.cwd ?? FileManager.default.homeDirectoryForCurrentUser.path(percentEncoded: false))
			let title = fork ? "Fork of \(session.displayTitle)" : session.displayTitle
			let chat = ChatModel(workingDirectory: folder, title: title, resumedSessionId: fork ? nil : session.id, history: history)
			// A fork gets its own name (the CLI records it as the transcript's custom-title), so the sidebar tells them apart.
			launch(chat, CLIConfiguration.fromSettings(workingDirectory: folder, resumeSessionId: session.id, forkSession: fork, name: fork ? title : nil))
		}

		private func launch(_ chat: ChatModel, _ configuration: CLIConfiguration) {
			add(chat)
			Task { await chat.run(CLIDriver(configuration: configuration)) }
		}
	}
#endif
