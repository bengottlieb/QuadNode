import SwiftUI
import QuadModels

/// Compact mode: a run of tool calls as one line ("Edited Foo.swift +12 −3"), expandable to their full cards.
struct ToolGroupRow: View {
	let group: ToolGroup
	@State private var isExpanded = false

	var body: some View {
		DisclosureGroup(isExpanded: $isExpanded) {
			VStack(alignment: .leading) {
				ForEach(group.calls, id: \.id) { call in
					ToolCallCard(call: call)
				}
			}
		} label: {
			ToolGroupLabel(group: group)
				.contentShape(.rect)
				.onTapGesture { withAnimation { isExpanded.toggle() } }
		}
	}
}

struct ToolGroupLabel: View {
	let group: ToolGroup

	var body: some View {
		let counts = group.lineCounts
		HStack(alignment: .firstTextBaseline) {
			Label(group.title, systemImage: group.systemImage)
				.lineLimit(1)
				.truncationMode(.middle)
			if counts.added > 0 { Text("+\(counts.added)").foregroundStyle(.green) }
			if counts.removed > 0 { Text("−\(counts.removed)").foregroundStyle(.red) }
			if group.isRunning {
				ProgressView().controlSize(.mini)
			} else if group.failedCount > 0 {
				Label(group.failedCount == group.calls.count ? "Failed" : "\(group.failedCount) failed", systemImage: "xmark.circle.fill")
					.foregroundStyle(.red)
			}
			Spacer(minLength: 0)
		}
		.font(.callout)
		.foregroundStyle(.secondary)
	}
}
