import SwiftUI
import QuadSessions

/// The only way the UI shows which provider runs a session: a small symbol, with the provider's name as the tooltip and
/// accessibility label. Never show the name as visible text.
struct ProviderIcon: View {
	let provider: SessionProvider?
	let name: String

	init(provider: SessionProvider?, name: String) {
		self.provider = provider
		self.name = name
	}

	init(session: SessionSummary) {
		self.init(provider: session.agent, name: session.agentName)
	}

	var body: some View {
		Image(systemName: Self.symbolName(for: provider))
			.help(name)
			.accessibilityLabel(name)
	}

	/// The one place a provider's symbol is chosen; swap in custom images here. Suggestive symbols, not logos: a sunburst-like
	/// asterisk for Anthropic, a hexagon path for OpenAI, a question mark for a provider this version doesn't know.
	static func symbolName(for provider: SessionProvider?) -> String {
		switch provider {
		case .claude: "asterisk"
		case .codex: "circle.hexagonpath"
		case .remote, nil: "questionmark.circle"
		}
	}
}

extension SessionSummary {
	/// The provider running the session: a remote session's agent on its node (nil if that node's agent is unknown here).
	var agent: SessionProvider? {
		remote.map(\.agent) ?? provider
	}
}
