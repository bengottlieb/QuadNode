import SwiftUI
import QuadSessions

/// The agent's task list: one row per step, with how many are completed in the header.
struct TasksSection: View {
	let list: SessionTaskList?

	var body: some View {
		if let list, !list.items.isEmpty {
			Section {
				ForEach(list.items.indices, id: \.self) { index in
					TaskRow(item: list.items[index])
				}
			} header: {
				HStack {
					Text("Tasks")
					Spacer()
					Text("\(list.completedCount) of \(list.items.count)")
						.monospacedDigit()
						.accessibilityLabel("\(list.completedCount) of \(list.items.count) completed")
				}
			}
		}
	}
}

struct TaskRow: View {
	let item: SessionTaskList.Item

	var body: some View {
		Label {
			Text(item.content)
		} icon: {
			Image(systemName: symbolName)
				.foregroundStyle(item.status == .inProgress ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
				.accessibilityLabel(item.status.displayName)
		}
		.foregroundStyle(item.status == .completed ? .secondary : .primary)
		.accessibilityElement(children: .combine)
	}

	private var symbolName: String {
		switch item.status {
		case .pending: "circle"
		case .inProgress: "circle.lefthalf.filled"
		case .completed: "checkmark.circle.fill"
		}
	}
}
