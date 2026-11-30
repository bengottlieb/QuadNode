import Foundation
import QuadModels

#if os(macOS)
	extension CLIDriver {
		/// Reads stdout and stderr to EOF, then waits for the exit and finishes `messages`.
		nonisolated func pump(stdout: FileHandle, stderr: FileHandle, exits: AsyncStream<CLITermination>) async {
			let errors = Task { await stderr.forEachLine { await self.appendStderr($0) } }
			await stdout.forEachLine { line in
				guard let message = Self.decode(line) else { return }
				await self.receive(message)
			}
			await errors.value
			for await exit in exits {
				await finish(exit)
			}
		}

		/// Decodes one stdout line; non-JSON lines become `.unknown(type: "", raw: .string(line))`. Blank lines are skipped.
		static func decode(_ line: Data) -> StreamMessage? {
			let text = String(decoding: line, as: UTF8.self)
			guard !text.trimmingCharacters(in: .whitespaces).isEmpty else { return nil }
			return (try? JSONLines.decode(StreamMessage.self, from: line)) ?? .unknown(type: "", raw: .string(text))
		}

		func receive(_ message: StreamMessage) {
			switch message {
			case .systemInit(let info):
				sessionId = info.sessionId
			case .controlResponse(let response):
				resolve(response)
			case .controlRequest(let request):
				switch request.body {
				case .canUseTool: openPermissionRequests.insert(request.requestId)
				case .unknown(let subtype, _): try? write(.errorResponse(requestId: request.requestId, message: "Unsupported control request subtype: \(subtype)"))
				}
			case .controlCancelRequest(let requestId):
				openPermissionRequests.remove(requestId)
			default:
				break
			}
			continuation.yield(message)
		}

		func appendStderr(_ line: Data) {
			stderrBuffer.append(line)
			stderrBuffer.append(UInt8(ascii: "\n"))
			if stderrBuffer.count > Self.stderrLimit { stderrBuffer.removeFirst(stderrBuffer.count - Self.stderrLimit) }
		}

		func finish(_ exit: CLITermination) {
			termination = CLITermination(reason: exit.reason, status: exit.status, stderr: stderrText)
			stdin = nil
			let pending = pendingControlRequests
			pendingControlRequests = [:]
			openPermissionRequests = []
			for request in pending.values { request.resume(throwing: CLIDriverError.processExited) }
			continuation.finish()
		}
	}
#endif
