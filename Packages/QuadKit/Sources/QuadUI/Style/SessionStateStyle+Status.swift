import SwiftUI
import QuadSessions

extension SessionBoardStatus {
	var style: SessionStateStyle { SessionStateStyle(self) }
	var symbolName: String { style.symbolName }
	var tint: Color { style.color }
	/// The lane's background: tinted for Needs You, neutral for the others.
	var laneFill: Color { self == .needsYou ? tint.opacity(0.12) : Color.secondary.opacity(0.08) }
}

extension SessionProcessStatus {
	var stateStyle: SessionStateStyle { SessionStateStyle(self) }
	var symbolName: String { stateStyle.symbolName }
	var tint: Color { stateStyle.color }
}
