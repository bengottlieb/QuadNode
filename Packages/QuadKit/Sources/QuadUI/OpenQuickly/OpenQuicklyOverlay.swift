import SwiftUI
import QuadSessions

/// Over the main window while Open Quickly is shown: the panel near the top centre; a click anywhere else cancels.
public struct OpenQuicklyOverlay: View {
	let workspace: Workspace
	@ScaledMetric private var panelWidth = 560
	@ScaledMetric private var topInset = 40

	public init(workspace: Workspace) {
		self.workspace = workspace
	}

	public var body: some View {
		if let state = workspace.openQuickly {
			ZStack(alignment: .top) {
				Color.clear
					.contentShape(.rect)
					.onTapGesture { workspace.cancelOpenQuickly() }
				OpenQuicklyPanel(workspace: workspace, state: state)
					.containerRelativeFrame(.horizontal) { width, _ in min(panelWidth, width * 0.9) }
					.padding(.top, topInset)
			}
		}
	}
}

/// The search field and, under it, the matching projects with one highlighted. Arrows move the highlight, Return
/// commits it, Escape cancels.
struct OpenQuicklyPanel: View {
	let workspace: Workspace
	let state: OpenQuicklyState
	@FocusState private var isFocused: Bool
	@ScaledMetric private var cornerRadius = 12
	@ScaledMetric private var maxListHeight = 360

	var body: some View {
		VStack(spacing: 0) {
			HStack {
				Image(systemName: "magnifyingglass")
					.foregroundStyle(.secondary)
				TextField("Open Quickly", text: Binding { state.query } set: { workspace.updateOpenQuickly(query: $0) })
					.textFieldStyle(.plain)
					.focused($isFocused)
					.onSubmit { workspace.commitOpenQuickly() }
					.accessibilityIdentifier("openQuickly.field")
			}
			.font(.title2)
			.padding()
			if !state.results.isEmpty {
				Divider()
				OpenQuicklyResults(workspace: workspace, state: state, maxHeight: maxListHeight)
			}
		}
		.background(.regularMaterial, in: .rect(cornerRadius: cornerRadius))
		.overlay { RoundedRectangle(cornerRadius: cornerRadius).strokeBorder(.separator) }
		.shadow(radius: cornerRadius)
		.onKeyPress(.upArrow) { workspace.moveOpenQuicklyHighlight(by: -1); return .handled }
		.onKeyPress(.downArrow) { workspace.moveOpenQuicklyHighlight(by: 1); return .handled }
		.onKeyPress(.escape) { workspace.cancelOpenQuickly(); return .handled }
		#if os(macOS)
			.onExitCommand { workspace.cancelOpenQuickly() }
		#endif
		.defaultFocus($isFocused, true)
		.onAppear { isFocused = true }
	}
}
