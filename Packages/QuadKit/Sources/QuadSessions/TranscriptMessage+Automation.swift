import Foundation
import QuadModels

#if os(macOS)
	extension TranscriptEntry {
		/// Ignore preamble entries. A reply or compact boundary before the first prompt means the
		/// start is missing, so a subsequent automated turn cannot establish this session's origin.
		func automationStart(for sessionID: String) -> Bool? {
			guard envelope?.isSidechain != true, envelope?.isMeta != true else { return nil }
			switch self {
			case .user(let message): return message.startedAutomation(sessionID: sessionID)
			case .assistant: return false
			case .system(let system) where system.subtype == "compact_boundary": return false
			default: return nil
			}
		}
	}

	private extension TranscriptMessage {
		func startedAutomation(sessionID: String) -> Bool {
			guard envelope.sessionId == sessionID, envelope.isCompactSummary != true else { return false }
			if turnOrigin == "scheduled" { return true }
			if origin?["kind"]?.stringValue == "task-notification", origin?["subkind"]?.stringValue == "scheduled-trigger" { return true }

			// SDK hosts also submit human prompts. An anonymous SDK invocation working in the user's
			// cache is typical of an unattended worker. Preserve named clients and ordinary workspaces.
			guard turnOrigin == "sdk", promptSource == "sdk", origin == nil, clientPlatform == nil,
			      envelope.entrypoint == "sdk-cli" || envelope.entrypoint == "claude-desktop",
			      let cwd = envelope.cwd else { return false }
			let directory = URL(filePath: cwd).standardizedFileURL.pathComponents
			return directory.starts(with: URL.cachesDirectory.standardizedFileURL.pathComponents)
		}
	}
#endif
