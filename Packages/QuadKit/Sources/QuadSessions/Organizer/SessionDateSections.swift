import Foundation

/// Sessions newest first under date headers, by the calendar day of `modified` relative to `now`; empty sections are left out.
public struct SessionDateSections: Sendable {
	public enum Bucket: Int, Sendable, Hashable, CaseIterable, Identifiable {
		case today, yesterday, previous7Days, previous30Days, earlier

		public var id: Int { rawValue }

		public var title: String {
			switch self {
			case .today: "Today"
			case .yesterday: "Yesterday"
			case .previous7Days: "Previous 7 Days"
			case .previous30Days: "Previous 30 Days"
			case .earlier: "Earlier"
			}
		}

		/// A day after `now` (clock skew, another Mac) counts as today.
		init(modified: Date, now: Date, calendar: Calendar) {
			let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: modified), to: calendar.startOfDay(for: now)).day ?? 0
			switch days {
			case ...0: self = .today
			case 1: self = .yesterday
			case 2...7: self = .previous7Days
			case 8...30: self = .previous30Days
			default: self = .earlier
			}
		}
	}

	public struct Section: Sendable, Identifiable {
		public let bucket: Bucket
		/// Newest first.
		public let sessions: [SessionSummary]

		public var id: Bucket { bucket }
	}

	/// In bucket order (Today first).
	public let sections: [Section]

	public init(sessions: [SessionSummary], now: Date, calendar: Calendar) {
		let grouped = Dictionary(grouping: sessions.sorted(by: SessionTree.newerFirst)) { Bucket(modified: $0.modified, now: now, calendar: calendar) }
		sections = Bucket.allCases.compactMap { bucket in grouped[bucket].map { Section(bucket: bucket, sessions: $0) } }
	}
}
