import Foundation
import QuadModels

/// A saved-search style collection in the sidebar.
public enum SmartCollection: Sendable, Hashable, Identifiable {
	case active, needsYou, running, pendingChanges, unresolved, today, thisWeek, expensive, tagged(String), pinned, done, hidden

	/// The fixed collections, in sidebar order (tag collections come from `SessionMetadataStore.allTags`).
	public static let builtIn: [SmartCollection] = [.active, .needsYou, .running, .pendingChanges, .unresolved, .today, .thisWeek, .expensive, .pinned, .done, .hidden]
	/// `.expensive`: cost above this many dollars.
	public static let expensiveThreshold = 1.0

	public var id: String {
		switch self {
		case .tagged(let tag): "tag:\(tag)"
		default: displayName
		}
	}

	public var displayName: String {
		switch self {
		case .active: "Active"
		case .needsYou: "Needs You"
		case .running: "Running"
		case .pendingChanges: "Pending Changes"
		case .unresolved: "Unresolved"
		case .today: "Today"
		case .thisWeek: "Last 7 Days"
		case .expensive: "Expensive"
		case .tagged(let tag): tag
		case .pinned: "Pinned"
		case .done: "Done"
		case .hidden: "Hidden"
		}
	}

	public var symbolName: String {
		switch self {
		case .active: "tray"
		case .needsYou: SessionBoardStatus.needsYou.symbolName
		case .running: SessionBoardStatus.running.symbolName
		case .pendingChanges: "tray.and.arrow.up"
		case .unresolved: SessionResolution.symbolName
		case .today: "sun.max"
		case .thisWeek: "calendar"
		case .expensive: "dollarsign.circle"
		case .tagged: "tag"
		case .pinned: "pin"
		case .done: SessionBoardStatus.done.symbolName
		case .hidden: "eye.slash"
		}
	}

	/// `.active` is every session neither archived in the desktop app nor hidden in QuadNode; `.hidden` lists the hidden ones. `.today` is the calendar day of `now`; `.thisWeek` is the rolling 7 days before `now`.
	/// `.pendingChanges` reads `pendingChanges`: the session's working copy (another node's session: its project there) has
	/// uncommitted changes or unpushed commits; archived and hidden sessions are excluded, as in `.active`.
	/// `.unresolved` reads `resolution` (`SessionResolution`), with archived and hidden sessions excluded too.
	public func matches(_ session: SessionSummary, metadata: SessionMetadata, activity: SessionActivity, pendingChanges: PendingChanges? = nil, resolution: SessionResolution? = nil, now: Date = .now, calendar: Calendar = .current) -> Bool {
		switch self {
		case .active: !session.isArchived && !metadata.isHidden
		case .needsYou: SessionBoardStatus(session, metadata: metadata, activity: activity, now: now) == .needsYou
		case .running: SessionBoardStatus(session, metadata: metadata, activity: activity, now: now) == .running
		case .pendingChanges: !session.isArchived && !metadata.isHidden && pendingChanges?.isPending == true
		case .unresolved: !session.isArchived && !metadata.isHidden && resolution?.isUnresolved == true
		case .today: calendar.isDate(session.modified, inSameDayAs: now)
		case .thisWeek: session.modified >= now - 7 * 86_400
		case .expensive: (session.costUSD ?? 0) > Self.expensiveThreshold
		case .tagged(let tag): metadata.tags.contains(tag)
		case .pinned: metadata.isPinned
		case .done: metadata.isDone
		case .hidden: metadata.isHidden
		}
	}
}
