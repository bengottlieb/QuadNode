import SwiftUI
import QuadLink

extension NodeLink {
	/// The move of the session `key` to this Mac to show beside it: one under way, else one that failed after it was
	/// confirmed (until it's dismissed).
	func shownMove(for key: TranscriptFollowKey) -> IncomingMove? {
		let moves = incomingMoves.values.filter { $0.ownerNodeID == key.nodeID && $0.sessionID == key.sessionID }
		return moves.first(where: \.isUnderWay) ?? moves.first(where: \.isFailed)
	}
}

extension IncomingMove {
	/// Confirmed and not finished: bytes arriving, or installing.
	var isUnderWay: Bool {
		switch status {
		case .transferring, .installing: true
		default: false
		}
	}

	var isFailed: Bool {
		if case .failed = status { return true }
		return false
	}
}

/// A move to this Mac in progress ("Moving to this Mac… 42%", Cancel until installing begins) or why it failed (Dismiss).
struct MoveProgressLine: View {
	let move: IncomingMove
	let cancel: () -> Void

	var body: some View {
		HStack {
			switch move.status {
			case .transferring(let received, let total):
				Label(MoveSessionText.progress("Moving to this Mac", received: received, total: total), systemImage: "laptopcomputer.and.arrow.down")
				ProgressView(value: total > 0 ? Double(received) / Double(total) : 0)
				Button("Cancel", action: cancel)
			case .installing:
				Label("Moving to this Mac…", systemImage: "laptopcomputer.and.arrow.down")
				ProgressView()
					.controlSize(.small)
				Spacer()
			case .failed(let reason):
				Label(MoveSessionText.failed(reason), systemImage: "exclamationmark.triangle")
					.foregroundStyle(.secondary)
				Spacer()
				Button("Dismiss", action: cancel)
			default:
				EmptyView()
			}
		}
		.font(.callout)
		.padding()
		.frame(maxWidth: .infinity)
		.background(.bar)
	}
}
