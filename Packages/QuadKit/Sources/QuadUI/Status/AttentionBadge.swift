import SwiftUI
import QuadSessions

extension Workspace {
	/// The aggregate badge of `sessions`, from their board columns.
	func attention(of sessions: [SessionSummary], now: Date = .now) -> SessionAttention {
		SessionAttention(sessions.lazy.map { SessionBoardStatus($0, metadata: self.metadata.metadata(for: $0.id), activity: self.activity(for: $0), now: now) })
	}

	/// Over every listed session, ignoring the collection, tags and search (automation sessions stay hidden unless shown).
	var listAttention: SessionAttention { attention(of: filtered(SessionFilter())) }
}

/// An exclamation mark when sessions need you, a spinner when some run, nothing otherwise.
struct AttentionIcon: View {
	let attention: SessionAttention

	var body: some View {
		switch attention {
		case .needsYou:
			Image(systemName: "exclamationmark.bubble.fill")
				.foregroundStyle(.orange)
		case .running:
			ProgressView()
				.controlSize(.mini)
		case .none:
			EmptyView()
		}
	}
}

/// The filter bar's summary of the whole list: icon and count, with "3 sessions need you" as tooltip.
struct AttentionIndicator: View {
	let attention: SessionAttention

	var body: some View {
		if let summary = attention.summary {
			HStack {
				AttentionIcon(attention: attention)
				Text(count, format: .number)
					.monospacedDigit()
					.foregroundStyle(.secondary)
			}
			.font(.caption)
			.fixedSize()
			.help(summary)
			.accessibilityElement(children: .ignore)
			.accessibilityLabel(summary)
		}
	}

	private var count: Int {
		switch attention {
		case .needsYou(let count), .running(let count): count
		case .none: 0
		}
	}
}
