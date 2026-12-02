import SwiftUI
import QuadModels

/// The tool-specific part of a card.
struct ToolCallBody: View {
	let call: ToolCall

	var body: some View {
		switch call.payload {
		case .edit, .multiEdit, .write:
			ForEach(Array(call.diffs.enumerated()), id: \.offset) { index, diff in
				DiffView(fileDiff: diff, expansionID: "\(call.id)#diff\(index)")
			}
			if let result = call.result, result.isError {
				CollapsibleText(text: result.text, isError: true, id: call.id + "#result")
			}
		case .bash(let bash):
			BashCommandView(command: bash)
			if let result = call.result {
				CollapsibleText(text: result.text.isEmpty ? "(no output)" : result.text, isError: result.isError, id: call.id + "#result")
			}
		case .other:
			if let result = call.result, !result.text.isEmpty {
				CollapsibleText(text: result.text, isError: result.isError, collapsedLineLimit: 6, id: call.id + "#result")
			}
		}
	}
}

/// A Bash command with its description.
struct BashCommandView: View {
	let command: BashCommand

	var body: some View {
		VStack(alignment: .leading) {
			if let description = command.description {
				Text(description).font(.caption).foregroundStyle(.secondary)
			}
			Text("$ " + command.command)
				.font(.callout.monospaced())
				.textSelection(.enabled)
				.frame(maxWidth: .infinity, alignment: .leading)
		}
	}
}
