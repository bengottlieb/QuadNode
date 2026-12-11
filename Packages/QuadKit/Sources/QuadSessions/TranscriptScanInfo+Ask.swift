import Foundation
import QuadModels

#if os(macOS)
	extension TranscriptScanner {
		/// A question an agent asked and the user hasn't answered yet. Agents in the desktop app end a turn with a
		/// `mcp__ccd_turn__wrap_up` tool call; a non-empty `ask` in its input means the turn waits on the user
		/// (docs/protocol.md §1, "Turn-ending asks"). An `AskUserQuestion` call waits on the user until its tool_result
		/// arrives (docs/protocol.md §1, "AskUserQuestion"); its first question is the ask.
		enum PendingAsk {
			static let toolSuffix = WrapUp.toolSuffix
			static let marker = Data(toolSuffix.utf8)
			static let questionMarker = Data(AskUserQuestion.toolName.utf8)
			static let userMarker = Data(#""type":"user""#.utf8)
			/// Bookkeeping lines (`tools-used`, `api-request-shape`, `data-flow-records`, ...) are written type-first and
			/// can name the tool (some list every tool schema); chained entries start with `parentUuid`.
			static let typeFirst = Data(#"{"type":""#.utf8)

			/// A main-agent ask call: its trimmed ask (nil when it has none) and, for AskUserQuestion, its tool_use id.
			struct Call {
				let ask: String?
				let toolUseID: String?
			}

			/// The newest ask call in `lines` (file order) decides: its ask, unless a typed prompt follows it or, for
			/// AskUserQuestion, its tool_result. Only chained lines naming either tool are decoded, so transcripts without
			/// one cost a byte search or two per line.
			static func find(in lines: [Data]) -> String? {
				findCall(in: lines)?.ask
			}

			/// `find`'s unanswered call: its ask and, for AskUserQuestion, its tool_use id.
			static func findCall(in lines: [Data]) -> (ask: String, toolUseID: String?)? {
				for index in lines.indices.reversed() where mightBeAsk(lines[index]) {
					guard let call = askCall(in: lines[index]) else { continue }
					guard let ask = call.ask else { return nil }
					let later = lines[(index + 1)...]
					if later.contains(where: isTypedPrompt) { return nil }
					if let id = call.toolUseID, later.contains(where: { isResult(of: id, $0) }) { return nil }
					return (ask, call.toolUseID)
				}
				return nil
			}

			static func mightBeAsk(_ line: Data) -> Bool {
				!line.starts(with: typeFirst) && (line.firstRange(of: marker) != nil || line.firstRange(of: questionMarker) != nil)
			}

			/// The ask call of a main-agent assistant entry: a wrap_up (its `ask`) or an AskUserQuestion (its first
			/// question); nil when the line isn't one.
			static func askCall(in line: Data) -> Call? {
				guard case .assistant(let message)? = try? JSONLines.decode(TranscriptEntry.self, from: line), message.envelope.isSidechain != true else { return nil }
				for case .toolUse(let block) in message.message.content {
					if block.name.hasSuffix(toolSuffix) {
						let ask = block.input["ask"]?.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines)
						return Call(ask: ask?.isEmpty == false ? ask : nil, toolUseID: nil)
					}
					if block.name == AskUserQuestion.toolName {
						let ask = AskUserQuestion(toolName: block.name, input: block.input)?.questions.first?.question.trimmingCharacters(in: .whitespacesAndNewlines)
						return Call(ask: ask, toolUseID: block.id)
					}
				}
				return nil
			}

			/// Tool results, meta/injected entries and notifications (`<…>` text) don't answer an ask.
			static func isTypedPrompt(_ line: Data) -> Bool {
				guard line.firstRange(of: userMarker) != nil, case .user(let message)? = try? JSONLines.decode(TranscriptEntry.self, from: line) else { return false }
				return message.typedPrompt != nil
			}

			/// A user entry holding the tool_result of `toolUseID`; only lines naming the id are decoded.
			static func isResult(of toolUseID: String, _ line: Data) -> Bool {
				guard line.firstRange(of: Data(toolUseID.utf8)) != nil, case .user(let message)? = try? JSONLines.decode(TranscriptEntry.self, from: line) else { return false }
				return message.message.content.contains { if case .toolResult(let result) = $0 { result.toolUseId == toolUseID } else { false } }
			}
		}
	}
#endif
