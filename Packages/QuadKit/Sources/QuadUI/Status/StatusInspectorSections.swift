import SwiftUI
import QuadSessions

/// The owning app and process (or the one that's gone).
struct OwnerSection: View {
	let status: SessionProcessStatus
	let desktopAppURL: URL?
	/// Archived in the desktop app.
	var isArchived = false

	var body: some View {
		if let owner = status.owner ?? status.staleOwner {
			Section(status.owner == nil ? "Last Owner" : "Owner") {
				LabeledContent("App", value: owner.app.displayName)
				if let pid = owner.pid {
					LabeledContent("Process", value: String(pid))
				}
				if let version = owner.version {
					LabeledContent("CLI version", value: version)
				}
				if let guarded = owner.isGuarded {
					LabeledContent("Guard", value: guarded ? "Active" : "Not active yet")
				}
				if owner.isRemoteControlled {
					LabeledContent("Remote Control", value: "Linked")
				}
				if let state = owner.status {
					LabeledContent("Reported state", value: [state, owner.waitingFor].compactMap { $0 }.joined(separator: " · "))
				}
				if !status.otherOwners.isEmpty {
					LabeledContent("Also open in", value: OpenElsewhereText.names(status.otherOwners.map(\.app)))
					Text(OpenElsewhereText.explanation(status.openApps))
						.font(.callout)
						.foregroundStyle(.secondary)
				}
				if isArchived {
					ArchivedRow()
				}
				if status.owner?.app == .desktop {
					ShowInDesktopAppButton(url: desktopAppURL)
				}
			}
		} else if isArchived {
			Section("Owner") {
				ArchivedRow()
			}
		}
	}
}

/// Says the session is archived in the desktop app.
struct ArchivedRow: View {
	var body: some View {
		LabeledContent("Desktop app", value: "Archived")
			.foregroundStyle(.secondary)
	}
}

/// The running turn: its elapsed time and what the main agent does right now.
struct ActivitySection: View {
	let status: SessionProcessStatus
	let now: Date

	var body: some View {
		if status.turnDuration(now: now) != nil || status.current != nil {
			Section("Current Turn") {
				if let duration = status.turnDuration(now: now) {
					LabeledContent("Elapsed", value: StatusText.elapsed(duration))
						.monospacedDigit()
				}
				switch status.current {
				case .tools(let tools):
					ForEach(tools) { tool in
						ToolActivityRow(tool: tool, now: now)
					}
				case .requesting(let since): StateRow(title: "Waiting for the model", since: since, now: now)
				case .thinking(let since): StateRow(title: "Thinking", since: since, now: now)
				case .writing(let since): StateRow(title: "Writing", since: since, now: now)
				case nil: EmptyView()
				}
			}
		}
	}
}

/// A running tool: name, input summary and how long it has run.
struct ToolActivityRow: View {
	let tool: SessionProcessStatus.ToolActivity
	let now: Date

	var body: some View {
		LabeledContent {
			if let start = tool.startedAt {
				Text(StatusText.elapsed(now.timeIntervalSince(start)))
					.monospacedDigit()
			}
		} label: {
			Text(tool.name)
			if let summary = tool.summary {
				Text(summary)
					.lineLimit(2)
			}
		}
	}
}

struct StateRow: View {
	let title: String
	let since: Date?
	let now: Date

	var body: some View {
		LabeledContent(title) {
			if let since {
				Text(StatusText.elapsed(now.timeIntervalSince(since)))
					.monospacedDigit()
			}
		}
	}
}

/// Subagents still running: what each was asked, its type, and its own current tool.
struct SubagentsSection: View {
	let subagents: [SessionProcessStatus.SubagentActivity]
	let now: Date

	var body: some View {
		if !subagents.isEmpty {
			Section("Subagents") {
				ForEach(subagents) { agent in
					SubagentRow(agent: agent, now: now)
				}
			}
		}
	}
}
