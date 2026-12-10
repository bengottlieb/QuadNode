import QuadSessions

extension SmartCollection {
	/// The collection's SF Symbol; a lane's collection has its state's (`SessionStateStyle`).
	var symbolName: String {
		switch self {
		case .active: "tray"
		case .needsYou: SessionStateStyle.needsYou.symbolName
		case .running: SessionStateStyle.running.symbolName
		case .pendingChanges: "tray.and.arrow.up"
		case .unresolved: SessionStateStyle.unresolved.symbolName
		case .today: "sun.max"
		case .thisWeek: "calendar"
		case .expensive: "dollarsign.circle"
		case .tagged: "tag"
		case .pinned: "pin"
		case .done: SessionStateStyle.done.symbolName
		case .hidden: "eye.slash"
		}
	}
}
