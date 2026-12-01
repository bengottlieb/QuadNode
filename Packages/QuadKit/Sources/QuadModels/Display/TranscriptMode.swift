import Foundation

/// How a session's transcript is presented. Raw values are persisted (settings, organizer.json): never rename them.
public enum TranscriptMode: String, Sendable, Hashable, Codable, CaseIterable, Identifiable {
	/// Every row: tool cards with inputs and results, diffs, thinking, system rows.
	case full
	/// Messages, with each run of tool calls collapsed to one expandable line.
	case compact
	/// The prompts and the agent's final reply per turn.
	case messages
	/// One row per turn: prompt, result, files changed, duration, cost.
	case outline
	/// Every file edit, grouped by file.
	case changes
	/// Turns, tool calls and subagents on a time axis.
	case timeline

	public var id: String { rawValue }

	public var displayName: String {
		switch self {
		case .full: "Full"
		case .compact: "Compact"
		case .messages: "Messages Only"
		case .outline: "Turn Outline"
		case .changes: "Changes"
		case .timeline: "Timeline"
		}
	}

	public var systemImage: String {
		switch self {
		case .full: "text.alignleft"
		case .compact: "text.justify.leading"
		case .messages: "bubble.left.and.bubble.right"
		case .outline: "list.bullet.rectangle"
		case .changes: "plus.forwardslash.minus"
		case .timeline: "chart.bar.xaxis"
		}
	}
}
