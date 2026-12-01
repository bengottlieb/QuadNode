import Foundation
import QuadModels

extension HostedSession {
	public var canSend: Bool { isProcessRunning && sendTask == nil && !draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }

	public func send() {
		guard canSend, let backend else { return }
		let submitted = draft
		let text = submitted.trimmingCharacters(in: .whitespacesAndNewlines)
		sendTask = Task {
			defer { sendTask = nil }
			do {
				try await backend.send(.userText(text))
				fold.appendUserText(text)
				if draft == submitted { draft = "" }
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
