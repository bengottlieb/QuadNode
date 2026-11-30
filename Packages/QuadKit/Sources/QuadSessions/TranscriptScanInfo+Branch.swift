import Foundation

#if os(macOS)
	extension TranscriptScanner.TailInfo {
		static let branchMarker = Data(#""gitBranch":""#.utf8)

		/// Takes the branch from a chained entry's raw bytes without decoding the line (tail lines can be
		/// large tool results). The CLI writes the envelope's `gitBranch` after `message`/`toolUseResult`, so the
		/// last unescaped `"gitBranch":"` is the envelope's; inside string content the quotes would be escaped.
		mutating func absorbBranch(_ line: Data) {
			guard gitBranch == nil, let marker = line.lastRange(of: Self.branchMarker) else { return }
			let rest = line[marker.upperBound...]
			guard let end = rest.firstIndex(of: UInt8(ascii: "\"")) else { return }
			gitBranch = Self.meaningfulBranch(String(decoding: rest[..<end], as: UTF8.self))
		}

		/// The CLI writes `"HEAD"` outside a git repository (and on a detached HEAD): not a branch to group by.
		static func meaningfulBranch(_ branch: String?) -> String? {
			guard let branch, !branch.isEmpty, branch != "HEAD", !branch.contains("\\") else { return nil }
			return branch
		}
	}
#endif
