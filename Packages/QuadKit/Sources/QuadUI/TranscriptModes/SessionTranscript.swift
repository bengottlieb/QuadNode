import SwiftUI
import QuadModels
import SharedSettings

/// A session's transcript in its view (its own, else the default setting), with the view picker in the toolbar.
/// Without a session id or workspace (a new session before its init message, previews) the default is shown.
struct SessionTranscript: View {
	let rows: [TranscriptRow]
	let sessionId: String?
	let workspace: Workspace?
	/// A turn is running: the timeline extends to now.
	var isRunning = false
	@Setting(DefaultTranscriptModeSetting.self) private var defaultMode
	@State private var scrollTarget: String?
	@State private var expansion = ExpansionState()

	var body: some View {
		let mode = override.wrappedValue ?? defaultMode
		TranscriptModeContent(rows: rows, mode: mode, isRunning: isRunning, scrollTarget: $scrollTarget) { turnId in
			if mode != .compact { override.wrappedValue = defaultMode == .compact ? nil : .compact }
			scrollTarget = turnId
		}
		.id(mode)
		.environment(expansion)
		.toolbar {
			ToolbarItem {
				TranscriptModePicker(override: override, defaultMode: defaultMode)
					.disabled(sessionId == nil || workspace == nil)
			}
		}
	}

	private var override: Binding<TranscriptMode?> {
		Binding {
			guard let sessionId, let workspace else { return nil }
			return workspace.transcriptMode(for: sessionId)
		} set: { mode in
			guard let sessionId, let workspace else { return }
			workspace.setTranscriptMode(mode, for: sessionId)
		}
	}
}

/// The view for one mode: the row list (Full, Compact, Messages) or a derived view. `jump` shows a turn in Compact.
struct TranscriptModeContent: View {
	let rows: [TranscriptRow]
	let mode: TranscriptMode
	let isRunning: Bool
	@Binding var scrollTarget: String?
	let jump: (String) -> Void

	var body: some View {
		switch mode {
		case .full, .compact, .messages:
			TranscriptView(items: TranscriptDisplayItem.items(rows, mode: mode, isRunning: isRunning), scrollTarget: $scrollTarget)
				.environment(\.transcriptReadingStyle, mode == .compact || mode == .messages)
		case .outline:
			TurnOutlineView(outline: TurnOutline.outline(rows), jump: jump)
		case .changes:
			ChangesView(files: FileChanges.changes(rows), jump: jump)
		case .timeline:
			TurnTimelineView(timeline: Timeline(rows, liveUntil: isRunning ? .now : nil), jump: jump)
		}
	}
}
