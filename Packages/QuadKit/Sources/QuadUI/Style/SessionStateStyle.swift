import SwiftUI
import QuadSessions

/// The one symbol and colour of each session state, for the sidebar, board, inspector and menu bar alike: the board
/// lanes plus the two problems of a stalled process. `symbolName` is the outline form and each state's differs in shape,
/// not only colour; status indicators draw it filled (`StateSymbol`), lane headers and menus as it is.
/// Working phases keep the native spinner (`PhaseIcon`), tinted with `running`'s colour.
/// Reach it through `SessionBoardStatus.style`/`tint`/`symbolName` or `SessionProcessStatus.stateStyle`/`tint`/`symbolName`.
enum SessionStateStyle: CaseIterable, Hashable {
	case needsYou, running, unresolved, paused, done, stalled, crashed

	/// A lane's state.
	init(_ lane: SessionBoardStatus) {
		switch lane {
		case .needsYou: self = .needsYou
		case .running: self = .running
		case .unresolved: self = .unresolved
		case .paused: self = .paused
		case .done: self = .done
		}
	}

	/// A process status's state: its phase's lane (`SessionBoardStatus(phase:)`: background work is Running, idle and
	/// not running are Paused), except that a stale process shows as stalled or crashed.
	init(_ status: SessionProcessStatus) {
		if status.phase == .stale {
			self = status.isCrashed ? .crashed : .stalled
		} else {
			self.init(SessionBoardStatus(phase: status.phase))
		}
	}

	var symbolName: String {
		switch self {
		case .needsYou: "exclamationmark.bubble"
		case .running: "play.circle"
		case .unresolved: "circle.dashed"
		case .paused: "pause.circle"
		case .done: "checkmark.circle"
		case .stalled: "exclamationmark.triangle"
		case .crashed: "xmark.octagon"
		}
	}

	var color: Color {
		switch self {
		case .needsYou: .needsYou
		case .running: .blue
		case .unresolved: .purple
		case .paused: .secondary
		case .done: .success
		case .stalled: .warning
		case .crashed: .failure
		}
	}
}

/// A state's symbol, filled, in its colour.
struct StateSymbol: View {
	let style: SessionStateStyle

	var body: some View {
		Image(systemName: style.symbolName)
			.symbolVariant(.fill)
			.foregroundStyle(style.color)
	}
}
