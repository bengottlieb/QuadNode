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

	/// A `line` read back (another node's published activity): the three fixed lines, else one tool named by the text
	/// before the first ": " with the rest as its summary. Start times aren't known. nil for an empty line.
	init?(line: String) {
		switch line {
		case "": return nil
		case "Waiting for the model…": self = .requesting(since: nil)
		case "Thinking…": self = .thinking(since: nil)
		case "Writing…": self = .writing(since: nil)
		default:
			guard let colon = line.range(of: ": ") else { self = .tools([.init(id: "activity", name: line)]); return }
			self = .tools([.init(id: "activity", name: String(line[..<colon.lowerBound]), summary: String(line[colon.upperBound...]))])
		}
	}
}
