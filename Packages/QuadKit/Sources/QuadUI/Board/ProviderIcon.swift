import SwiftUI
import QuadSessions

/// The session's provider as a small symbol, with its name as the tooltip and accessibility label.
struct ProviderIcon: View {
	let session: SessionSummary

	var body: some View {
		Image(systemName: session.agentSymbol)
			.help(session.agentName)
			.accessibilityLabel(session.agentName)
	}
}

extension SessionSummary {
	/// A neutral letter symbol for `agentName`: "a" for Anthropic, "o" for OpenAI, a question mark for a provider this
	/// version doesn't know.
	var agentSymbol: String {
		switch remote.map(\.agent) ?? provider {
		case .claude: "a.circle"
		case .codex: "o.circle"
		case .remote, nil: "questionmark.circle"
		}
	}
}
