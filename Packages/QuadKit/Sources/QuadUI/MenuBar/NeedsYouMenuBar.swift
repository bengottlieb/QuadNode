#if os(macOS)
	import SwiftUI
	import QuadSessions
	import SharedSettings

	/// The menu bar item: the sessions needing you on any Mac (the board's Needs You lane), with their count beside the
	/// symbol, and how many run on each Mac. Shown while `ShowsMenuBarItemSetting` is on; works with the main window closed.
	public struct NeedsYouMenuBar: Scene {
		let workspace: Workspace
		@Setting(ShowsMenuBarItemSetting.self) private var isInserted

		public init(workspace: Workspace) {
			self.workspace = workspace
		}

		public var body: some Scene {
			MenuBarExtra(isInserted: Binding(get: { isInserted }, set: { if $0 != isInserted { isInserted = $0 } })) {
				MenuBarPanel(workspace: workspace)
			} label: {
				MenuBarLabel(workspace: workspace)
			}
			.menuBarExtraStyle(.window)
		}
	}

	/// The board's Needs You symbol, with the count beside it when sessions need you.
	struct MenuBarLabel: View {
		let workspace: Workspace

		var body: some View {
			let count = workspace.menuBarSummary().count
			if count > 0 {
				Label {
					Text(count, format: .number)
				} icon: {
					Image(systemName: SessionBoardStatus.needsYou.symbolName)
						.symbolVariant(.fill)
				}
				.labelStyle(.titleAndIcon)
				.accessibilityLabel(SessionAttention.needsYou(count).summary ?? "")
			} else {
				Image(systemName: SessionBoardStatus.needsYou.symbolName)
					.accessibilityLabel("QuadNode")
			}
		}
	}
#endif
