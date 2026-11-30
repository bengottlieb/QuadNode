import Foundation
import QuadModels

#if os(macOS)
	extension TranscriptScanner {
		/// A question an agent ended its turn with and the user hasn't answered yet. Agents in the desktop app end
		/// a turn with a `mcp__ccd_turn__wrap_up` tool call; a non-empty `ask` in its input means the turn waits on
		/// the user (docs/protocol.md §1, "Turn-ending asks").
		enum PendingAsk {
			static let toolSuffix = "ccd_turn__wrap_up"
			static let marker = Data(toolSuffix.utf8)
			static let userMarker = Data(#""type":"user""#.utf8)
			/// Bookkeeping lines (`tools-used`, `api-request-shape`, `data-flow-records`, ...) are written type-first and
			/// can name the tool (some list every tool schema); chained entries start with `parentUuid`.
			static let typeFirst = Data(#"{"type":""#.utf8)

			/// The newest wrap_up call in `lines` (file order) decides: its `ask`, unless a typed prompt follows it.
			/// Only chained lines naming the tool are decoded, so transcripts without one cost a byte search per line.
			static func find(in lines: [Data]) -> String? {
				for index in lines.indices.reversed() where mightBeWrapUp(lines[index]) {
					guard let call = wrapUpAsk(in: lines[index]) else { continue }
					guard let ask = call else { return nil }
					return lines[(index + 1)...].contains(where: isTypedPrompt) ? nil : ask
				}
				return nil
			}

			static func mightBeWrapUp(_ line: Data) -> Bool {
				!line.starts(with: typeFirst) && line.firstRange(of: marker) != nil
			}

			/// `.some` with the trimmed `ask` (nil when absent or empty) for a main-thread assistant entry's wrap_up
			/// call; nil when the line isn't one.
			static func wrapUpAsk(in line: Data) -> String?? {
				guard case .assistant(let message)? = try? JSONLines.decode(TranscriptEntry.self, from: line), message.envelope.isSidechain != true else { return nil }
				for case .toolUse(let block) in message.message.content where block.name.hasSuffix(toolSuffix) {
					let ask = block.input["ask"]?.stringValue?.trimmingCharacters(in: .whitespacesAndNewlines)
					return .some(ask?.isEmpty == false ? ask : nil)
				}
				return nil
			}

			/// Tool results, meta/injected entries and notifications (`<…>` text) don't answer an ask.
			static func isTypedPrompt(_ line: Data) -> Bool {
				guard line.firstRange(of: userMarker) != nil, case .user(let message)? = try? JSONLines.decode(TranscriptEntry.self, from: line) else { return false }
				return message.typedPrompt != nil
			}
		}
	}
#endif
