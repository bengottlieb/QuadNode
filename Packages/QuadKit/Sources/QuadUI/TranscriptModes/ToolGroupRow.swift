import SwiftUI
import QuadModels

/// Compact mode: a run of tool calls as one line ("Edited Foo.swift, ran 3 commands ›"), expandable to their full cards.
struct ToolGroupRow: View {
	let group: ToolGroup

	var body: some View {
		ExpandableRow(id: group.id, showsChevron: false) {
			ToolGroupLabel(group: group)
		} content: {
			VStack(alignment: .leading) {
				ForEach(group.calls, id: \.id) { call in
					ToolCallCard(call: call)
				}
			}
		}
	}
}

/// The group's summary in secondary text with the chevron after it; images the calls returned sit at the trailing edge.
struct ToolGroupLabel: View {
	let group: ToolGroup
	@Expanded private var isExpanded: Bool

	init(group: ToolGroup) {
		self.group = group
		_isExpanded = Expanded(id: group.id)
	}

	var body: some View {
		let (phrases, more) = group.summary
		let counts = group.lineCounts
		HStack {
			HStack(alignment: .firstTextBaseline, spacing: 0) {
				Text(phrases)
					.lineLimit(1)
					.truncationMode(.tail)
				if more > 0 { Text(" " + ToolGroup.more(more)).layoutPriority(1) }
				if let failed { Text(failed).layoutPriority(1) }
			}
			.lineLimit(1)
			if counts.added > 0 { Text("+\(counts.added)").foregroundStyle(.diffAdded) }
			if counts.removed > 0 { Text("−\(counts.removed)").foregroundStyle(.diffRemoved) }
			ExpansionChevron(isExpanded: isExpanded)
			if group.isRunning { ProgressView().controlSize(.mini) }
			Spacer(minLength: 0)
			ToolGroupThumbnails(images: group.images)
		}
		.foregroundStyle(.secondary)
		.readingFont(.secondary)
	}

	private var failed: String? {
		switch group.failedCount {
		case 0: nil
		case group.calls.count: group.calls.count == 1 ? ", failed" : ", all failed"
		case let count: ", \(count) failed"
		}
	}
}
