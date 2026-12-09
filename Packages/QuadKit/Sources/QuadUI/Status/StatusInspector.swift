import SwiftUI
import QuadModels
import QuadSessions

/// The inspector beside the detail: the selected stored or hosted session's live process status, section by section
/// (empty sections are left out). Elapsed times tick every second.
public struct StatusInspector: View {
	let workspace: Workspace
	@State private var loadedUsage: LoadedUsage?

	public init(workspace: Workspace) {
		self.workspace = workspace
	}

	public var body: some View {
		StatusInspectorContent(workspace: workspace, usage: usage)
			.task(id: workspace.usageKey) {
				guard let key = workspace.usageKey, let session = workspace.usageSession else { return loadedUsage = nil }
				let usage = await workspace.usage(of: session)
				if !Task.isCancelled { loadedUsage = LoadedUsage(sessionID: key.sessionID, usage: usage) }
			}
	}

	/// The loaded usage while it belongs to the selected session (kept while the same session's usage reloads).
	private var usage: SessionUsage? {
		guard let loadedUsage, loadedUsage.sessionID == workspace.usageKey?.sessionID else { return nil }
		return loadedUsage.usage
	}

}

/// The inspector's form for what's selected.
struct StatusInspectorContent: View {
	let workspace: Workspace
	let usage: SessionUsage?

	var body: some View {
		if let session = workspace.selectedSession, session.provider == .codex {
			Form {
				LabeledContent("Provider") { ProviderIcon(session: session) }
				LabeledContent("Last activity") { Text(session.modified, format: .dateTime) }
				Text("Read-only session history").foregroundStyle(.secondary)
				UsageSection(status: nil, usage: usage)
			}
			.formStyle(.grouped)
		} else if let session = workspace.selectedSession, let remote = session.remote {
			TimelineView(.periodic(from: .now, by: 1)) { context in
				RemoteStatusForm(status: workspace.status(for: session), remote: remote, isHidden: session.isHidden, now: context.date)
			}
		} else if let status = selectedStatus {
			TimelineView(.periodic(from: .now, by: 1)) { context in
				StatusForm(status: status, desktopButton: ShowInDesktopAppButton(workspace: workspace, sessionID: workspace.selectedDesktopSessionID), isArchived: workspace.selectedSession?.isArchived == true, isHidden: workspace.selectedSession?.isHidden == true, usage: usage, now: context.date)
			}
		} else {
			ContentUnavailableView("No Session Selected", systemImage: "gauge.with.dots.needle.33percent")
		}
	}

	private var selectedStatus: SessionProcessStatus? {
		if let hosted = workspace.selectedHostedSession { return workspace.status(for: hosted) }
		return workspace.selectedSession.map { workspace.status(for: $0) }
	}
}

struct StatusForm: View {
	let status: SessionProcessStatus
	let desktopButton: ShowInDesktopAppButton
	let isArchived: Bool
	let isHidden: Bool
	let usage: SessionUsage?
	let now: Date

	var body: some View {
		Form {
			PhaseSection(status: status, now: now)
			OwnerSection(status: status, desktopButton: desktopButton, isArchived: isArchived, isHidden: isHidden)
			ActivitySection(status: status, now: now)
			TasksSection(list: status.taskList)
			SubagentsSection(subagents: status.subagents, now: now)
			BackgroundTasksSection(tasks: status.backgroundTasks, now: now)
			ProcessesSection(status: status, now: now)
			UsageSection(status: status, usage: usage)
			APIErrorSection(error: status.apiError, usageLimit: status.usageLimit(now: now), now: now)
		}
		.formStyle(.grouped)
	}
}
