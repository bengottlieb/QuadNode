import Foundation

public extension SessionProcessStatus.CurrentActivity {
	/// A short plain line on what the main agent is doing, worded like the board card's activity line: "Thinking…",
	/// "Writing…", "Waiting for the model…", or the oldest running tool as "Bash: Run tests" (a subagent launch only when
	/// no other tool runs). nil for an empty tool list.
	var line: String? {
		switch self {
		case .requesting: return "Waiting for the model…"
		case .thinking: return "Thinking…"
		case .writing: return "Writing…"
		case .tools(let tools):
			guard let tool = tools.first(where: { !$0.isSubagent }) ?? tools.first else { return nil }
			return tool.summary.map { "\(tool.name): \($0)" } ?? tool.name
		}
	}
}
