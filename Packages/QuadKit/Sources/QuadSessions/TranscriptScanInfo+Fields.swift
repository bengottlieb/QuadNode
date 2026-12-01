import Foundation
import QuadModels

#if os(macOS)
	extension TranscriptScanner.HeadInfo {
		/// Skip tool schemas, attachment bodies and other arbitrary JSON on preamble lines. Only
		/// candidate prompts and session-start signals need the full transcript decoder.
		mutating func absorbHeadLine(_ line: Data) {
			if let fields = try? JSONDecoder().decode(HeadFields.self, from: line), let type = fields.type {
				switch type {
				case "user", "custom-title", "agent-name", "summary", "last-prompt": break
				case "assistant" where isAutomation == nil: break
				case "system" where isAutomation == nil && fields.subtype == "compact_boundary": break
				default:
					if cwd == nil, let path = fields.cwd, !path.isEmpty { cwd = path }
					if gitBranch == nil { gitBranch = TranscriptScanner.TailInfo.meaningfulBranch(fields.gitBranch) }
					return
				}
			}
			if let entry = try? JSONLines.decode(TranscriptEntry.self, from: line) { absorb(entry) }
		}

		private struct HeadFields: Decodable {
			let type: String?
			let subtype: String?
			let cwd: String?
			let gitBranch: String?
		}
	}

	extension TranscriptScanner.TailInfo {
		mutating func absorbMetadata(_ line: Data) {
			guard let fields = try? JSONDecoder().decode(MetadataFields.self, from: line) else {
				if let entry = try? JSONLines.decode(TranscriptEntry.self, from: line) { absorb(entry) }
				return
			}
			switch fields.type {
			case "custom-title": customTitle = customTitle ?? fields.customTitle
			case "agent-name": agentName = agentName ?? fields.agentName
			case "summary": summary = summary ?? fields.summary
			case "last-prompt": lastPrompt = lastPrompt ?? fields.lastPrompt
			case "cost-state": costUSD = costUSD ?? fields.totalCostUSD
			default: break
			}
		}

		private struct MetadataFields: Decodable {
			let type: String
			let customTitle: String?
			let agentName: String?
			let summary: String?
			let lastPrompt: String?
			let totalCostUSD: Double?
		}
	}
#endif
