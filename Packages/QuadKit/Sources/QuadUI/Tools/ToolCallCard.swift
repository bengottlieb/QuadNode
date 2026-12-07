import SwiftUI
import QuadModels

/// A tool call and its result: header (name, summary, status), the tool-specific body
/// (diff for edits, command + output for Bash, result otherwise), and the raw input on demand.
struct ToolCallCard: View {
	let call: ToolCall
	@ScaledMetric private var cornerRadius = 8

	var body: some View {
		VStack(alignment: .leading) {
			ToolCallHeader(call: call)
			ToolCallBody(call: call)
			if let images = call.result?.images, !images.isEmpty { ImageStrip(images: images) }
			if call.input != .null {
				ExpandableRow(id: call.id + "#input") {
					Text("Input").font(.caption)
				} content: {
					CollapsibleText(text: call.input.prettyString, id: call.id + "#input-text")
				}
			}
		}
		.padding()
		.background(.background.secondary.opacity(0.5), in: .rect(cornerRadius: cornerRadius))
		.overlay(RoundedRectangle(cornerRadius: cornerRadius).strokeBorder(call.isError ? AnyShapeStyle(.red.opacity(0.7)) : AnyShapeStyle(.separator)))
	}
}

struct ToolCallHeader: View {
	let call: ToolCall

	var body: some View {
		HStack(alignment: .firstTextBaseline) {
			Label(call.name, systemImage: ToolDisplay.systemImage(for: call.name))
				.fontWeight(.semibold)
			Text(ToolDisplay.summary(name: call.name, input: call.input))
				.font(.callout.monospaced())
				.foregroundStyle(.secondary)
				.lineLimit(1)
				.truncationMode(.middle)
			Spacer()
			ToolCallStatus(call: call)
		}
	}
}

struct ToolCallStatus: View {
	let call: ToolCall

	var body: some View {
		if let result = call.result {
			Image(systemName: result.isError ? "xmark.circle.fill" : "checkmark.circle.fill")
				.foregroundStyle(result.isError ? .red : .green)
				.help(result.isError ? "Failed" : "Done")
		} else {
			ProgressView().controlSize(.small)
		}
	}
}

#if DEBUG
	#Preview("Tool cards") {
		ScrollView {
			VStack {
				ForEach(PreviewData.toolCalls, id: \.id) { call in
					ToolCallCard(call: call)
				}
			}
			.padding()
		}
	}
#endif
