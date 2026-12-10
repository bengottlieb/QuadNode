import SwiftUI
import QuadSessions

/// The card's meta line in secondary: the provider icon (only for a session not run by Claude), then project · branch ·
/// how long ago it was active (`age`, nil while the reason line shows a lane timer) · cost. The branch truncates in the
/// middle; when the line doesn't fit, the cost goes first.
struct BoardCardMetaLine: View {
	let session: SessionSummary
	let project: String?
	let age: String?

	var body: some View {
		ViewThatFits(in: .horizontal) {
			BoardCardMetaItems(session: session, parts: parts(showsCost: true))
			BoardCardMetaItems(session: session, parts: parts(showsCost: false))
		}
		.foregroundStyle(.secondary)
		.lineLimit(1)
	}

	private func parts(showsCost: Bool) -> [BoardCardMetaPart] {
		var parts: [BoardCardMetaPart] = []
		if let project { parts.append(.project(project)) }
		if let branch = session.gitBranch, !branch.isEmpty { parts.append(.branch(branch)) }
		if let age { parts.append(.age(age)) }
		if showsCost, let cost = session.costUSD { parts.append(.cost(cost)) }
		return parts
	}
}

enum BoardCardMetaPart: Hashable {
	case project(String)
	case branch(String)
	case age(String)
	case cost(Double)
}

struct BoardCardMetaItems: View {
	let session: SessionSummary
	let parts: [BoardCardMetaPart]

	var body: some View {
		HStack {
			if session.agent != .claude { ProviderIcon(session: session) }
			ForEach(Array(parts.enumerated()), id: \.element) { index, part in
				if index > 0 { Text("·") }
				BoardCardMetaText(part: part)
			}
		}
	}
}

struct BoardCardMetaText: View {
	let part: BoardCardMetaPart

	var body: some View {
		switch part {
		case .project(let name): Text(name)
		case .branch(let branch): Text(branch).truncationMode(.middle).help(branch)
		case .age(let age): Text(age).fixedSize()
		case .cost(let cost): Text(cost, format: .currency(code: "USD")).monospacedDigit().fixedSize()
		}
	}
}
