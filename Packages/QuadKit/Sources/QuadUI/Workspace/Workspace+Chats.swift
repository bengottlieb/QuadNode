import Foundation
import QuadSessions

/// Chats running in QuadNode and how they map to stored sessions and the selection.
extension Workspace {
	public var selectedSession: SessionSummary? {
		guard case .session(let id) = selection else { return nil }
		return sessions.first { $0.id == id }
	}

	public func chat(id: UUID) -> ChatModel? {
		chats.first { $0.id == id }
	}

	/// The QuadNode chat continuing this stored session, if any.
	public func chat(for session: SessionSummary) -> ChatModel? {
		chats.first { $0.sessionId == session.id }
	}

	/// Resume (continue in place) or fork (continue as a new session) a stored, non-live session.
	public func canContinue(_ session: SessionSummary?) -> Bool {
		guard let session else { return false }
		return !session.isReadOnly && chat(for: session) == nil
	}

	/// Adds a chat to "Running in QuadNode". When its process later exits cleanly it is removed again;
	/// after a failure it stays (marked Exited) until dismissed.
	public func add(_ chat: ChatModel, select: Bool = true) {
		chats.append(chat)
		if select { selection = .chat(chat.id) }
		chat.onExit = { [weak self] chat in
			guard chat.exitError == nil else { return }
			Task { await self?.remove(chat) }
		}
	}

	/// The chat shown for the current selection (selected directly, or continuing the selected session).
	public var selectedChat: ChatModel? {
		switch selection {
		case .chat(let id): chat(id: id)
		case .session: selectedSession.flatMap(chat(for:))
		case nil: nil
		}
	}

	/// Stops the chat's agent and removes it from "Running in QuadNode".
	public func close(_ chat: ChatModel) async {
		await chat.stop()
		await remove(chat)
	}

	/// Removes a chat whose process has ended; if it was selected, its stored session is selected instead.
	public func remove(_ chat: ChatModel) async {
		let wasSelected = selectedChat?.id == chat.id
		chats.removeAll { $0.id == chat.id }
		guard wasSelected else { return }
		selection = chat.sessionId.map(SidebarSelection.session)
		await refresh()
	}
}
