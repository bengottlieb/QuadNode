import SwiftUI
import QuadSessions
import SharedSettings

/// Sessions hosted in QuadNode, the filter bar, pinned sessions, then stored sessions as a project → branch tree
/// (or, grouped by session, one list under date headers).
public struct SessionSidebar: View {
	@Bindable var workspace: Workspace
	@Setting(SidebarCollapsedSetting.self) private var collapsed
	@Setting(SidebarFilterSetting.self) private var storedFilter
	@Setting(SidebarSortOrderSetting.self) private var sortOrder
	@Setting(SidebarGroupingSetting.self) private var grouping
	@State private var listed: Set<String> = []

	public init(workspace: Workspace) {
		self.workspace = workspace
	}

	public var body: some View {
		let tree = workspace.sessionTree(workspace.filter, order: sortOrder)
		List(selection: $workspace.selection) {
			if !workspace.hostedSessions.isEmpty {
				Section("Running in QuadNode") {
					ForEach(workspace.hostedSessions) { hosted in
						HostedSessionRow(hosted: hosted, workspace: workspace)
							.tag(SidebarSelection.hosted(hosted.id))
					}
				}
			}
			if !tree.pinned.isEmpty {
				Section("Pinned") {
					ForEach(SessionNesting.rows(tree.pinned)) { row in
						SessionListRow(session: row.session, showsBranch: true, depth: row.depth, workspace: workspace)
					}
				}
			}
			if sortOrder == .recent && grouping == .session {
				DateSectionedSessions(sessions: tree.listedSessions, workspace: workspace)
			} else {
				ForEach(tree.projects) { project in
					ProjectSection(project: project, expansion: expansion, listed: listed, workspace: workspace)
				}
			}
		}
		.onChange(of: tree.disclosureIDs, initial: true) { _, ids in listed = ids }
		.scrollEdgeEffectStyle(.hard, for: .top)
		.safeAreaBar(edge: .top) {
			SidebarFilterBar(workspace: workspace)
		}
		.safeAreaInset(edge: .bottom) {
			if let error = workspace.codexHistoryError {
				VStack(alignment: .leading) {
					Label("Couldn't Load OpenAI History", systemImage: "exclamationmark.triangle")
					Text(error).foregroundStyle(.secondary)
					Button("Try Again") { Task { await workspace.refreshCodexHistory() } }
				}
				.font(.caption)
				.padding()
				.frame(maxWidth: .infinity, alignment: .leading)
				.background(.bar)
			}
		}
		.searchable(text: $workspace.filter.searchText, placement: .sidebar, prompt: "Search sessions")
		.overlay {
			SidebarPlaceholder(workspace: workspace, isEmpty: tree.isEmpty)
		}
		.sheet(item: $workspace.tagEditorSession) { session in
			TagEditor(session: session, metadata: workspace.metadata)
		}
		.onAppear {
			let saved = SidebarFilterStorage(stored: storedFilter)
			workspace.filter.collection = saved.filter.collection
			workspace.filter.tags = saved.filter.tags
			workspace.filter.isLocalOnly = saved.filter.isLocalOnly
			workspace.showsAutomationSessions = saved.showsAutomationSessions
		}
		.onChange(of: SidebarFilterStorage(workspace.filter, showsAutomationSessions: workspace.showsAutomationSessions)) { _, new in storedFilter = new.stored }
		.modifier(SelectionRestoration(workspace: workspace))
		.task {
			await workspace.refresh()
			await workspace.watchChanges()
		}
		.task { await workspace.refreshCodexHistory() }
		.task { await workspace.watchRemoteNodes() }
		.task { await workspace.watchAppActivation() }
		.task {
			await workspace.watchStatuses()
		}
	}

	private var expansion: Binding<SidebarExpansion> {
		Binding { SidebarExpansion(stored: collapsed) } set: { collapsed = $0.stored }
	}
}
