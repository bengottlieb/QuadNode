import SwiftUI
import QuadSessions

/// A sidebar row's leading state symbol, aligned with the title's first line: the `StateSymbol` of the row's state
/// (`SessionStateStyle(row:status:)`), or, while the session works, the native spinner `PhaseIcon` draws (no symbol
/// animations: see its comment). The spinner sits over the hidden symbol, so the row keeps its alignment and width.
/// Every state's symbol sits hidden beneath it, so the badge is as wide as the widest and every row's title starts at
/// the same place. The phase text (`StatusText.rowSymbolHelp`) is its tooltip and accessibility label.
struct PhaseBadge: View {
	let style: SessionStateStyle
	let status: SessionProcessStatus?
	let lane: SessionBoardStatus

	var body: some View {
		let isWorking = status?.phase.isWorking == true
		let help = StatusText.rowSymbolHelp(status, lane: lane, now: .now)
		ZStack {
			ForEach(SessionStateStyle.allCases, id: \.self) { each in
				StateSymbol(style: each)
					.hidden()
			}
			StateSymbol(style: style)
				.opacity(isWorking ? 0 : 1)
		}
		.overlay {
			if isWorking, let status {
				PhaseIcon(status: status)
			}
		}
		.help(help)
		.accessibilityElement(children: .ignore)
		.accessibilityLabel(help)
	}
}
