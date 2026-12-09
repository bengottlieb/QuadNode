#if os(macOS)
	import SwiftUI
	import QuadSessions
	import SharedSettings

	/// The menu bar item's window: the sessions needing you, then how many run on each Mac; one quiet line when there's
	/// neither. Clicking a session brings the main window to the front with it selected.
	struct MenuBarPanel: View {
		let workspace: Workspace
		@Environment(\.openWindow) private var openWindow
		@Environment(\.dismiss) private var dismiss
		@Setting(ShowsBoardSetting.self) private var showsBoard
		@ScaledMetric private var width = 320

		var body: some View {
			let summary = workspace.menuBarSummary()
			VStack(alignment: .leading) {
				if summary.isEmpty {
					Text("Nothing needs you")
						.foregroundStyle(.secondary)
				} else {
					MenuBarNeedsYouList(sessions: summary.needsYou, workspace: workspace, open: open)
					if !summary.running.isEmpty {
						Divider()
						MenuBarRunningLine(running: summary.running)
					}
				}
			}
			.padding()
			.frame(width: width, alignment: .leading)
		}

		/// Like opening a board card: closes the board, selects the session (Back/Forward records it), then shows the
		/// main window.
		private func open(_ session: SessionSummary) {
			showsBoard = false
			workspace.select(session)
			MainWindow.bringToFront(openWindow: openWindow)
			dismiss()
		}
	}

	/// "Needs You" and its sessions, or "Nothing needs you".
	struct MenuBarNeedsYouList: View {
		let sessions: [SessionSummary]
		let workspace: Workspace
		let open: (SessionSummary) -> Void

		var body: some View {
			if sessions.isEmpty {
				Text("Nothing needs you")
					.foregroundStyle(.secondary)
			} else {
				Text(SessionBoardStatus.needsYou.displayName)
					.font(.headline)
				ScrollView {
					VStack(alignment: .leading) {
						ForEach(sessions) { session in
							MenuBarSessionRow(session: session, workspace: workspace) { open(session) }
						}
					}
				}
				.scrollBounceBehavior(.basedOnSize)
				.frame(maxHeight: Self.maxListHeight)
			}
		}

		/// The list takes its content's height up to most of the screen's usable height, then scrolls.
		private static var maxListHeight: CGFloat? {
			NSScreen.main.map { $0.visibleFrame.height * 0.7 }
		}
	}

	/// "Running: This Mac 2 · Studio 1".
	struct MenuBarRunningLine: View {
		let running: [MenuBarSummary.RunningMac]

		var body: some View {
			LabeledContent(SessionBoardStatus.running.displayName) {
				Text(running.map { "\($0.name) \($0.count)" }.joined(separator: " · "))
					.monospacedDigit()
			}
			.font(.callout)
		}
	}
#endif
