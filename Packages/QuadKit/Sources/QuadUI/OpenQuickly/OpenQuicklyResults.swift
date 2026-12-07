import SwiftUI
import QuadSessions

/// The matching projects, as tall as their rows up to `maxHeight` (scrolling past it), keeping the highlighted one in view.
struct OpenQuicklyResults: View {
	let workspace: Workspace
	let state: OpenQuicklyState
	let maxHeight: CGFloat
	@State private var rowsHeight: CGFloat = 0

	var body: some View {
		ScrollViewReader { proxy in
			ScrollView {
				OpenQuicklyRows(workspace: workspace, state: state)
					.onGeometryChange(for: CGFloat.self) { $0.size.height } action: { rowsHeight = $0 }
			}
			.scrollBounceBehavior(.basedOnSize)
			.onChange(of: state.highlighted) { _, index in proxy.scrollTo(index) }
		}
		.frame(height: min(rowsHeight, maxHeight))
	}
}

struct OpenQuicklyRows: View {
	let workspace: Workspace
	let state: OpenQuicklyState
	@ScaledMetric private var inset = 4

	var body: some View {
		VStack(spacing: 0) {
			ForEach(Array(state.results.enumerated()), id: \.element.id) { index, result in
				Button { workspace.commitOpenQuickly(at: index) } label: {
					OpenQuicklyRow(result: result, isHighlighted: index == state.highlighted)
				}
				.buttonStyle(.plain)
				.id(index)
				.accessibilityIdentifier("openQuickly.row.\(index)")
				.accessibilityAddTraits(index == state.highlighted ? .isSelected : [])
			}
		}
		.padding(.vertical, inset)
	}
}

/// One project: its icon, name, path (or git remote) and session count; the highlighted row in the accent colour.
struct OpenQuicklyRow: View {
	let result: ProjectQuickMatch.Candidate
	let isHighlighted: Bool
	@ScaledMetric private var inset = 6

	var body: some View {
		HStack {
			Image(systemName: result.key.symbolName)
				.font(.title3)
				.foregroundStyle(isHighlighted ? AnyShapeStyle(.white) : AnyShapeStyle(.secondary))
			VStack(alignment: .leading) {
				Text(result.key.displayName)
					.font(.headline)
				if let path = result.key.quickOpenPath {
					Text(path)
						.font(.caption)
						.foregroundStyle(isHighlighted ? AnyShapeStyle(.white.opacity(0.8)) : AnyShapeStyle(.secondary))
						.truncationMode(.middle)
				}
			}
			.lineLimit(1)
			Spacer()
			Text(result.count == 1 ? "1 session" : "\(result.count) sessions")
				.font(.caption)
				.monospacedDigit()
				.foregroundStyle(isHighlighted ? AnyShapeStyle(.white.opacity(0.8)) : AnyShapeStyle(.secondary))
		}
		.foregroundStyle(isHighlighted ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
		.padding(.horizontal)
		.padding(.vertical, inset)
		.background(isHighlighted ? AnyShapeStyle(.tint) : AnyShapeStyle(.clear), in: .rect(cornerRadius: inset))
		.padding(.horizontal, inset)
		.contentShape(.rect)
		.accessibilityElement(children: .combine)
	}
}

extension ProjectKey {
	/// The path with the home folder as `~` (or a project only other nodes have: its git remote); nil for Scratch and
	/// sessions without a cwd.
	var quickOpenPath: String? {
		let help = help
		guard !help.isEmpty, help != displayName else { return nil }
		return help.hasPrefix("/") ? (help as NSString).abbreviatingWithTildeInPath : help
	}
}
