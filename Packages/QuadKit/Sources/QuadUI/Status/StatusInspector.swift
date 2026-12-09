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
				LabeledContent("Provider", value: "OpenAI")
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

/// The phase, since when, and why it waits or what went wrong.
struct PhaseSection: View {
	let status: SessionProcessStatus
	let now: Date

	var body: some View {
		Section {
			Label(status.isCrashed ? "Crashed" : status.phase.displayName, systemImage: status.symbolName)
				.font(.headline)
				.foregroundStyle(status.tint)
			if let since = phaseSince {
				LabeledContent("Since") {
					RelativeTimeText(date: since)
				}
			}
			if let explanation = PhaseExplanation.text(for: status, now: now) {
				Text(explanation)
					.foregroundStyle(.secondary)
			}
		}
	}

	/// When the phase began, as far as known: the turn's start while working, else the owner's last status change,
	/// else the last activity.
	private var phaseSince: Date? {
		if status.phase == .inFlight, let start = status.turnStartedAt { return start }
		return status.owner?.statusSince ?? status.lastActivityAt
	}
}

/// What a phase means for the user, where the label alone doesn't say it.
enum PhaseExplanation {
	static func text(for status: SessionProcessStatus, now: Date) -> String? {
		switch status.phase {
		case .stale where status.isCrashed:
			"The process that owned this session ended without cleaning up. Nothing runs it now; resume it to continue."
		case .stale:
			"The process is alive and busy, but nothing was written for \(status.lastActivityAt.map { StatusText.elapsed(now.timeIntervalSince($0)) } ?? "a long time"), no tool runs and it uses almost no CPU."
		case .waitingForYou:
			StatusText.waiting(status)
		case .inactive:
			"No process has this session open."
		default:
			nil
		}
	}
}
