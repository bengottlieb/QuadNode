import Foundation
import QuadModels
import QuadSessions

#if os(macOS)
	/// One served follow's feed: opens the transcript at the follower's cursor (or the recent backfill), sends what's
	/// there (an empty chunk when nothing is, so the follower knows where it stands), then every `poll` (`cloudPoll`
	/// through iCloud) sends the lines completed since, batched, until the follow ends, expires or a send fails.
	extension NodeLink {
		func startFeed(_ key: ServedFollow.Key, url: URL, cursor: Int?, generation: Int, backfillBytes: Int) -> Task<Void, Never>? {
			guard let owner = node?.id else { return nil }
			let settings = followSettings
			return Task { [weak self] in
				guard var reader = await BlockingIO.run({ try? TranscriptLineReader(url: url, cursor: cursor, backfillBytes: backfillBytes) }) else {
					self?.feedEnded(key, generation: generation, refusing: true)
					return
				}
				var isFirst = true
				while !Task.isCancelled, self?.isServing(key, generation: generation) == true {
					let (lines, advanced) = await Self.read(reader)
					reader = advanced
					if isFirst || !lines.isEmpty {
						isFirst = false
						let chunks = await Self.chunks(owner: owner, session: key.session, startLine: reader.nextLine - lines.count, firstLine: reader.firstLine, lines: lines)
						for chunk in chunks where !Task.isCancelled {
							guard await self?.deliver(chunk, to: key, generation: generation) == true else {
								self?.feedEnded(key, generation: generation)
								return
							}
						}
					}
					try? await Task.sleep(for: self?.feedPoll(key) ?? settings.poll)
				}
			}
		}

		/// The lines completed since the last read (none if the file can't be read now), and the advanced reader.
		@concurrent private static func read(_ reader: TranscriptLineReader) async -> ([Data], TranscriptLineReader) {
			var reader = reader
			let lines = (try? reader.read()) ?? []
			return (lines, reader)
		}

		@concurrent private static func chunks(owner: String, session: String, startLine: Int, firstLine: Int, lines: [Data]) async -> [TranscriptChunk] {
			TranscriptChunk.forNearby(owner: owner, session: session, startLine: startLine, firstLine: firstLine, lines: lines)
		}
	}
#endif
