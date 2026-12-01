import Foundation

#if os(macOS)
	enum CodexHistoryError: LocalizedError {
		case missingExecutable, disconnected, timedOut, invalidReply
		case server(Int?, String)

		var errorDescription: String? {
			switch self {
			case .missingExecutable: "The OpenAI command-line tool could not be found."
			case .disconnected: "The session history service disconnected."
			case .timedOut: "The session history service timed out."
			case .invalidReply: "The session history service returned an invalid response."
			case .server(_, let message): message
			}
		}

		var unsupportedHistoryMethod: Bool {
			guard case .server(let code, let message) = self else { return false }
			return code == -32601 || message.localizedCaseInsensitiveContains("not supported")
				|| message.localizedCaseInsensitiveContains("paginated history")
		}
	}
#endif
