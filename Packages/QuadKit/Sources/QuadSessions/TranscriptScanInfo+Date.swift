import Foundation
import QuadModels

#if os(macOS)
	extension TranscriptScanner.TailInfo {
		static let timestampMarker = Data(#""timestamp":""#.utf8)

		/// The newest chained entry's timestamp: the session's last activity. Type-first lines (metadata, bookkeeping)
		/// are skipped, as the CLI rewrites them onto old transcripts. A byte search picks the candidates; only the
		/// envelope of the first match is decoded (tool input/results can hold their own `"timestamp"` keys, so the
		/// raw bytes can't tell which one is the envelope's), and the scan stops once a date is found.
		mutating func absorbTimestamp(_ line: Data) {
			guard lastEntryAt == nil, !line.starts(with: TranscriptScanner.PendingAsk.typeFirst), line.firstRange(of: Self.timestampMarker) != nil else { return }
			lastEntryAt = (try? JSONLines.decode(TranscriptEnvelope.self, from: line))?.date
		}
	}
#endif
