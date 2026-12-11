import Foundation
import QuadModels

#if os(macOS)
	extension TranscriptScanner {
		/// What the start of a transcript tells us.
		struct HeadInfo {
			let sessionID: String
			var cwd: String?
			var firstPrompt: String?
			var isAutomation: Bool?
			/// Fallback when the tail has no entry carrying a branch.
			var gitBranch: String?

			var isComplete: Bool { cwd != nil && firstPrompt != nil }

			mutating func absorb(_ entry: TranscriptEntry) {
				if cwd == nil, let value = entry.envelope?.cwd, !value.isEmpty { cwd = value }
				if gitBranch == nil { gitBranch = TailInfo.meaningfulBranch(entry.envelope?.gitBranch) }
				if isAutomation == nil { isAutomation = entry.automationStart(for: sessionID) }
				if firstPrompt == nil, case .user(let message) = entry { firstPrompt = message.typedPrompt }
			}
		}

		/// What the end of a transcript tells us. Fed newest line first, so the first value seen wins.
		struct TailInfo {
			var customTitle: String?
			var agentName: String?
			var summary: String?
			var lastPrompt: String?
			var gitBranch: String?
			var costUSD: Double?
			var pendingAsk: String?
			var pendingQuestionID: String?
			/// The newest chained entry's timestamp.
			var lastEntryAt: Date?

			static let markers = ["custom-title", "agent-name", "last-prompt", "summary", "cost-state"].map { Data("\"\($0)\"".utf8) }

			/// Cheap pre-filter: the CLI writes metadata lines as `{"type":"custom-title",...}`, so only the
			/// first bytes are searched. Lines that pass are decoded and checked properly.
			static func mightBeMetadata(_ line: Data) -> Bool {
				let prefix = line.prefix(40)
				return markers.contains { prefix.firstRange(of: $0) != nil }
			}

			mutating func absorb(_ entry: TranscriptEntry) {
				switch entry {
				case .customTitle(_, let title): customTitle = customTitle ?? title
				case .agentName(_, let name): agentName = agentName ?? name
				case .summary(let text, _): summary = summary ?? text
				case .lastPrompt(_, let prompt, _): lastPrompt = lastPrompt ?? prompt
				case .unknown(let entry) where entry.type == "cost-state": costUSD = costUSD ?? entry.raw["totalCostUSD"]?.doubleValue
				default: break
				}
			}
		}
	}
#endif
