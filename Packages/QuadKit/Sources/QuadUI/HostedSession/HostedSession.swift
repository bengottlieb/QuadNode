import Foundation
import Observation
import QuadModels

/// A session running in QuadNode: owns the CLI driver, folds its output into `fold`,
/// and forwards the user's prompts, approvals and interrupts.
@MainActor @Observable public final class HostedSession: Identifiable {
	public let id = UUID()
	public internal(set) var fold: TranscriptFold
	public var draft = ""
	public let workingDirectory: URL?
	/// The session this hosted session resumed (nil for a new session; a fork gets a new id from `system/init`).
	public private(set) var resumedSessionId: String?
	enum Lifecycle { case ready, starting, running, stopping, stopped }
	private var lifecycle = Lifecycle.ready
	public var isProcessRunning: Bool { lifecycle == .running }
	/// Set when the process ended on its own with a failure (also shown as an error row).
	public private(set) var exitError: String?
	/// Called when the process ends on its own (not via `stop()`), after `exitError` is set.
	@ObservationIgnored public var onExit: (@MainActor (HostedSession) -> Void)?

	@ObservationIgnored private var stopTask: Task<Bool, Never>?
	@ObservationIgnored private var consumeTask: Task<Void, Never>?
	@ObservationIgnored var backend: (any SessionBackend)?
	@ObservationIgnored var generation = 0
	var sendTask: Task<Void, Never>?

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

	/// Connects a backend. The stream buffers messages until stdin is ready.
	public func run(_ backend: any SessionBackend) async {
		guard lifecycle == .ready else { return }
		self.backend = backend
		lifecycle = .starting
		generation += 1
		let startingGeneration = generation
		do {
			try await backend.start()
			guard lifecycle == .starting, generation == startingGeneration else { return }
			lifecycle = .running
			consume(backend)
		} catch {
			guard lifecycle == .starting, generation == startingGeneration else { return }
			lifecycle = .stopped
			let problem = "Couldn't start the agent: \(error.localizedDescription)"
			exitError = problem
			fold.appendError(problem)
			onExit?(self)
		}
	}

	/// Replaces the previous backend once its shutdown has been confirmed.
	public func restart(sessionId: String, history: TranscriptFold, backend: any SessionBackend) async {
		if lifecycle != .stopped, !(await stop()) { return }
		lifecycle = .ready
		resumedSessionId = sessionId
		fold = history
		exitError = nil
		await run(backend)
	}

	/// A failed shutdown leaves the backend attached so Stop can be retried.
	@discardableResult public func stop() async -> Bool {
		if lifecycle == .stopped { return true }
		if let stopTask { return await stopTask.value }
		lifecycle = .stopping
		consumeTask?.cancel()
		let stopping = Task {
			defer { stopTask = nil }
			do {
				try await backend?.shutdown()
				await sendTask?.value
				fold.finishProcess()
				lifecycle = .stopped
				return true
			} catch {
				fold.appendError(error.localizedDescription)
				return false
			}
		}
		stopTask = stopping
		return await stopping.value
	}

	/// Folds every message; when the stream ends on its own (not via `stop()`), reports a failed exit.
	private func consume(_ backend: any SessionBackend) {
		consumeTask = Task { [weak self] in
			for await message in backend.messages {
				await self?.sendTask?.value
				guard !Task.isCancelled else { return }
				self?.apply(message)
			}
			guard !Task.isCancelled else { return }
			let problem = await backend.exitProblem()
			await self?.sendTask?.value
			guard !Task.isCancelled, let self else { return }
			fold.finishProcess()
			lifecycle = .stopped
			exitError = problem ?? (draft.isEmpty ? nil : "The agent exited with an unsent draft.")
			if let exitError { fold.appendError(exitError) }
			onExit?(self)
		}
	}

	/// Folds one message; a prompt a hook refused goes back into an empty composer.
	private func apply(_ message: StreamMessage) {
		fold.apply(message)
		if let unsent = fold.takeUnsentPrompt(), draft.isEmpty { draft = unsent }
	}
}
