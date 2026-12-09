import Foundation

/// The status board: one column per `SessionBoardStatus`, sessions newest first. It shows sessions modified in
/// the last `activeWindow` (and any that need you or are running, however old), plus sessions marked done within
/// `doneWindow` (by `doneAt`, else their modification date). A session that would be Paused but is unresolved
/// (`isUnresolved`) goes to Unresolved instead, however old, scratch or not. Scratch sessions are left out of Paused
/// (the sidebar's Scratch group still lists them).
public struct SessionBoard: Sendable {
	public static let activeWindow: TimeInterval = 14 * 86_400
	public static let doneWindow: TimeInterval = 7 * 86_400

	public struct Column: Sendable, Identifiable {
		public let status: SessionBoardStatus
		public let sessions: [SessionSummary]

		public var id: SessionBoardStatus { status }
	}

	/// Every status, in `SessionBoardStatus.allCases` order, empty columns included.
	public let columns: [Column]

	public init(sessions: [SessionSummary], now: Date = .now, metadata: (SessionSummary) -> SessionMetadata, activity: (SessionSummary) -> SessionActivity, isScratch: (SessionSummary) -> Bool = { _ in false }, isUnresolved: (SessionSummary) -> Bool = { _ in false }) {
		var byStatus: [SessionBoardStatus: [SessionSummary]] = [:]
		for session in sessions.sorted(by: SessionTree.newerFirst) {
			let info = metadata(session)
			var status = SessionBoardStatus(session, metadata: info, activity: activity(session), now: now)
			if status == .paused, isUnresolved(session) { status = .unresolved }
			guard Self.isShown(session, status: status, metadata: info, now: now), status != .paused || !isScratch(session) else { continue }
			byStatus[status, default: []].append(session)
		}
		columns = SessionBoardStatus.allCases.map { Column(status: $0, sessions: byStatus[$0] ?? []) }
	}

	public func sessions(_ status: SessionBoardStatus) -> [SessionSummary] {
		columns.first { $0.status == status }?.sessions ?? []
	}

	static func isShown(_ session: SessionSummary, status: SessionBoardStatus, metadata: SessionMetadata, now: Date) -> Bool {
		switch status {
		case .done: (metadata.doneAt ?? session.modified) >= now - doneWindow
		case .needsYou, .running, .unresolved: true
		case .paused: session.modified >= now - activeWindow
		}
	}
}
