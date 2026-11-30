import SwiftUI
import QuadModels

/// What the tool would do: a diff for edits, the command for Bash (editable once
/// `editedCommand` is set), raw JSON otherwise.
struct ApprovalPayloadView: View {
	let request: PermissionRequest
	@Binding var editedCommand: String?
	@ScaledMetric private var editorLines = 4

	var body: some View {
		switch request.payload {
		case .edit, .multiEdit, .write:
			let call = ToolCall(id: request.toolUseId, name: request.toolName, input: request.input)
			ForEach(Array(call.diffs.enumerated()), id: \.offset) { _, diff in
				DiffView(fileDiff: diff, collapsedLineLimit: 20)
			}
		case .bash(let bash):
			if let command = editedCommand {
				TextField("Command", text: Binding { command } set: { editedCommand = $0 }, axis: .vertical)
					.font(.callout.monospaced())
					.lineLimit(1...Int(editorLines))
					.textFieldStyle(.roundedBorder)
			} else {
				BashCommandView(command: bash)
			}
		case .other:
			CollapsibleText(text: request.input.prettyString, collapsedLineLimit: 8)
		}
	}
}

extension ToolDisplay {
	static func command(in input: JSONValue) -> String {
		input["command"]?.stringValue ?? ""
	}
}

#if DEBUG
	#Preview("Approval") {
		VStack {
			ForEach(PreviewData.approvals) { approval in
				ApprovalCard(approval: approval, queuedCount: 1) { _ in }
			}
		}
		.padding()
	}
#endif
