import Foundation
import QuadModels

#if os(macOS)
	/// Builds a `SessionSummary` from just the head and tail of a transcript, without decoding the whole file:
	/// the head gives `cwd` and the first prompt, the tail the latest title, `last-prompt`, branch, cost, pending ask and last activity date.
	enum TranscriptScanner {
		static let chunkSize = 64 << 10
		/// Give up looking for `cwd`/the first prompt after this many bytes.
		static let headLimit = 2 << 20
		/// Metadata entries (custom-title, last-prompt, ...) are appended repeatedly, so the tail holds the latest.
		static let tailSize = 512 << 10
		static let titleLength = 80

		static func summary(for url: URL, size: Int, modified: Date) throws -> SessionSummary {
			let handle = try FileHandle(forReadingFrom: url)
			defer { try? handle.close() }
			let id = url.deletingPathExtension().lastPathComponent
			let head = try scanHead(handle, sessionID: id)
			let tail = try scanTail(handle, size: size)
			let title = tail.customTitle ?? tail.agentName ?? tail.summary ?? head.firstPrompt.map(truncated)
			var summary = SessionSummary(id: id, fileURL: url, cwd: head.cwd, title: title, lastPrompt: tail.lastPrompt, modified: tail.lastEntryAt ?? modified, gitBranch: tail.gitBranch ?? head.gitBranch, costUSD: tail.costUSD, pendingAsk: tail.pendingAsk)
			summary.isAutomation = head.isAutomation ?? false
			summary.pendingQuestionID = tail.pendingQuestionID
			return summary
		}

		static func scanHead(_ handle: FileHandle, sessionID: String) throws -> HeadInfo {
			var info = HeadInfo(sessionID: sessionID)
			var buffer = Data()
			var consumed = 0
			while !info.isComplete, consumed < headLimit {
				let chunk = try handle.read(upToCount: chunkSize) ?? Data()
				consumed += chunk.count
				buffer += chunk
				let atEnd = chunk.isEmpty
				let end = atEnd ? buffer.endIndex : buffer.lastIndex(of: UInt8(ascii: "\n"))
				guard let end else { continue }
				for line in JSONLines.lines(in: buffer[..<end]) where !info.isComplete {
					info.absorbHeadLine(line)
				}
				if atEnd { break }
				buffer = Data(buffer[(end + 1)...])
			}
			return info
		}

		static func scanTail(_ handle: FileHandle, size: Int) throws -> TailInfo {
			let start = max(0, size - tailSize)
			try handle.seek(toOffset: UInt64(start))
			var lines = (try handle.readToEnd() ?? Data()).split(separator: UInt8(ascii: "\n"))
			if start > 0 { lines = Array(lines.dropFirst()) }
			var info = TailInfo()
			let pending = PendingAsk.findCall(in: lines)
			info.pendingAsk = pending?.ask
			info.pendingQuestionID = pending?.toolUseID
			for line in lines.reversed() {
				info.absorbBranch(line)
				info.absorbTimestamp(line)
				guard TailInfo.mightBeMetadata(line) else { continue }
				info.absorbMetadata(line)
			}
			return info
		}

		static func truncated(_ text: String) -> String {
			let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
			var title = ""
			var previousWasNewline = false
			for character in trimmed {
				if character.isNewline {
					if previousWasNewline { continue }
					title.append(" ")
				} else {
					title.append(character)
				}
				if title.count > titleLength { return String(title.prefix(titleLength - 1)) + "…" }
				previousWasNewline = character.isNewline
			}
			return title
		}
	}
#endif
