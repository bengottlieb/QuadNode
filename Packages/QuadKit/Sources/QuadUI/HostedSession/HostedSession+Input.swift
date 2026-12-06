import Foundation
import QuadModels

extension HostedSession {
	public var canSend: Bool { isProcessRunning && sendTask == nil && !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

	public func send() {
		guard canSend else { return }
		let submitted = draft
		submit(submitted.trimmingCharacters(in: .whitespacesAndNewlines)) { [weak self] in
			if self?.draft == submitted { self?.draft = "" }
		}
	}

	/// Sends `text` as a prompt without touching the composer's draft (a prompt from another node); false when it can't
	/// be sent now: the process isn't running, a send is in progress, or the text is empty.
	@discardableResult public func send(text: String) -> Bool {
		let text = text.trimmingCharacters(in: .whitespacesAndNewlines)
		guard isProcessRunning, sendTask == nil, !text.isEmpty, backend != nil else { return false }
		submit(text) {}
		return true
	}

	private func submit(_ text: String, then sent: @escaping @MainActor () -> Void) {
		guard let backend else { return }
		sendTask = Task {
			defer { sendTask = nil }
			do {
				try await backend.send(.userText(text))
				fold.appendUserText(text)
				sent()
			} catch {
				fold.appendError(error.localizedDescription)
			}
		}
	}

	public func interrupt() {
		guard isProcessRunning, let backend else { return }
		perform { try await backend.interrupt() }
	}

	public func respond(to approval: PendingApproval, with decision: PermissionDecision) {
		guard fold.pendingApprovals.first?.id == approval.id, let backend else { return }
		fold.resolveApproval(approval.id)
		perform { try await backend.send(.permissionResponse(requestId: approval.id, decision: decision)) }
	}

	private func perform(_ operation: @escaping @Sendable () async throws -> Void) {
		let operationGeneration = generation
		Task {
			do {
				try await operation()
			} catch {
				if generation == operationGeneration { fold.appendError(error.localizedDescription) }
			}
		}
	}
}
