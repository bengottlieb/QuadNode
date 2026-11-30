import Foundation
import QuadModels

#if os(macOS)
	extension CLIDriver {
		/// Writes one line to stdin. Actor isolation plus a synchronous write keeps lines whole and ordered.
		public func send(_ message: StdinMessage) async throws {
			try write(message)
		}

		public func sendUserText(_ text: String) async throws {
			try write(.userText(text))
		}

		/// Answers a `can_use_tool` request. Ignored if the request was already answered or withdrawn by `control_cancel_request`.
		public func respond(to request: ControlRequest, with decision: PermissionDecision) async throws {
			guard openPermissionRequests.remove(request.requestId) != nil else { return }
			try write(.permissionResponse(requestId: request.requestId, decision: decision))
		}

		/// Sends an `interrupt` control request to stop the current turn and waits for the CLI's reply.
		public func interrupt() async throws {
			_ = try await sendControlRequest(.interrupt)
		}

		/// Sends `initialize` and stores the reply in `initializeInfo`. `start()` already does this.
		@discardableResult public func initialize() async throws -> JSONValue {
			let info = try await sendControlRequest(.initialize)
			initializeInfo = info
			return info
		}

		/// Sends a control request and returns the success payload of its `control_response`.
		/// Throws `controlRequestFailed` on an error reply, `processExited` if the CLI exits first.
		public func sendControlRequest(_ request: OutgoingControlRequest) async throws -> JSONValue {
			let requestId = "req_" + UUID().uuidString.lowercased()
			return try await withCheckedThrowingContinuation { continuation in
				do {
					try write(.controlRequest(requestId: requestId, request))
					pendingControlRequests[requestId] = continuation
				} catch {
					continuation.resume(throwing: error)
				}
			}
		}

		func resolve(_ response: ControlResponse) {
			guard let continuation = pendingControlRequests.removeValue(forKey: response.requestId) else { return }
			if response.isSuccess {
				continuation.resume(returning: response.payload ?? .null)
			} else {
				continuation.resume(throwing: CLIDriverError.controlRequestFailed(response.error ?? "Unknown error"))
			}
		}

		func write(_ message: StdinMessage) throws {
			guard let stdin else { throw CLIDriverError.notRunning }
			try stdin.write(contentsOf: JSONLines.encode(message))
		}
	}
#endif
