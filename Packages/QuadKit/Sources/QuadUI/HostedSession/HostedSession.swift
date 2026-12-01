import Foundation
import Observation
import QuadModels
#if os(macOS)
import QuadDriver
#endif

/// A session running in QuadNode: owns the CLI driver, folds its output into `fold`,
/// and forwards the user's prompts, approvals and interrupts.
@MainActor @Observable public final class HostedSession: Identifiable {
	public let id = UUID()
	public private(set) var fold: TranscriptFold
	public var draft = ""
	public let workingDirectory: URL?
	/// The session this hosted session resumed (nil for a new session; a fork gets a new id from `system/init`).
	public private(set) var resumedSessionId: String?
	public private(set) var isProcessRunning = false
	/// Set when the process ended on its own with a failure (also shown as an error row).
	public private(set) var exitError: String?
	/// Called when the process ends on its own (not via `stop()`), after `exitError` is set.
	@ObservationIgnored public var onExit: (@MainActor (HostedSession) -> Void)?

	@ObservationIgnored private var consumeTask: Task<Void, Never>?
	@ObservationIgnored private var backend: (any SessionBackend)?

	public var title: String

	/// `history` is what's already on screen for a resumed or forked session.
	public init(workingDirectory: URL?, title: String? = nil, resumedSessionId: String? = nil, history: TranscriptFold = TranscriptFold()) {
		self.workingDirectory = workingDirectory
		self.title = title ?? workingDirectory?.lastPathComponent ?? "New Session"
		self.resumedSessionId = resumedSessionId
		self.fold = history
	}

	/// The session id once known: from the CLI's init message, else the resumed id.
	public var sessionId: String? { fold.sessionId ?? resumedSessionId }
	public var canSend: Bool { !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && isProcessRunning }

	/// Connects a backend and starts folding its messages.
	public func run(_ backend: any SessionBackend) async {
		self.backend = backend
		isProcessRunning = true
		consume(backend)
		do {
			try await backend.start()
		} catch {
			fold.appendError("Couldn't start the agent: \(error.localizedDescription)")
			isProcessRunning = false
		}
	}

	/// Runs a new backend in place of the stopped one (Reload): `history` is the transcript as it is now.
	public func restart(sessionId: String, history: TranscriptFold, backend: any SessionBackend) async {
		await stop()
		resumedSessionId = sessionId
		fold = history
		exitError = nil
		await run(backend)
	}

	public func send() {
		let text = draft.trimmingCharacters(in: .whitespacesAndNewlines)
		guard !text.isEmpty, let backend else { return }
		draft = ""
		fold.appendUserText(text)
		perform { try await backend.send(.userText(text)) }
	}

	public func interrupt() {
		guard let backend else { return }
		perform { try await backend.interrupt() }
	}

	public func respond(to approval: PendingApproval, with decision: PermissionDecision) {
		fold.resolveApproval(approval.id)
		guard let backend else { return }
		perform { try await backend.send(.permissionResponse(requestId: approval.id, decision: decision)) }
	}

	public func stop() async {
		consumeTask?.cancel()
		await backend?.shutdown()
		fold.finishProcess()
		isProcessRunning = false
	}

	/// Folds every message; when the stream ends on its own (not via `stop()`), reports a failed exit.
	private func consume(_ backend: any SessionBackend) {
		consumeTask = Task { [weak self] in
			for await message in backend.messages {
				self?.apply(message)
			}
			guard !Task.isCancelled else { return }
			let problem = await backend.exitProblem()
			guard let self else { return }
			fold.finishProcess()
			isProcessRunning = false
			if let problem { fold.appendError(problem) }
			exitError = problem
			onExit?(self)
		}
	}

	/// Folds one message; a prompt a hook refused goes back into an empty composer.
	private func apply(_ message: StreamMessage) {
		fold.apply(message)
		if let unsent = fold.takeUnsentPrompt(), draft.isEmpty { draft = unsent }
	}

	private func perform(_ operation: @escaping @Sendable () async throws -> Void) {
		Task {
			do {
				try await operation()
			} catch {
				fold.appendError(error.localizedDescription)
			}
		}
	}
}
