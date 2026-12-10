import SwiftUI
import QuadSessions

/// While its status is current (the Mac is connected, or was heard from recently): the phase (and why it waits) and the
/// current turn, plus how many subagents and background tasks run. Otherwise the status it last sent, marked as
/// possibly out of date.
struct RemoteStatusSections: View {
	let status: SessionProcessStatus
	let remote: RemoteSession
	let now: Date

	var body: some View {
		if remote.isStatusCurrent {
			PhaseSection(status: status, now: now)
			ActivitySection(status: status, now: now)
			if !status.subagents.isEmpty || !status.backgroundTasks.isEmpty {
				Section("Running") {
					LabeledContent("Subagents", value: status.subagents.count, format: .number)
					LabeledContent("Background tasks", value: status.backgroundTasks.count, format: .number)
				}
			}
		} else {
			Section {
				Label("Status Unknown", systemImage: "questionmark.circle")
					.font(.headline)
					.foregroundStyle(.secondary)
				LabeledContent("Last known", value: (SessionPhase(rawValue: remote.session.phase) ?? .inactive).displayName)
				if let activity = remote.session.activity {
					LabeledContent("Last activity", value: activity)
				}
				Text("\(remote.nodeName) isn't connected, so this may be out of date.")
					.foregroundStyle(.secondary)
			}
		}
	}
}

/// Project (and its pending changes there), branch, agent, folder on that Mac, the last prompt, an unanswered question and the last activity.
struct RemoteSessionSection: View {
	let remote: RemoteSession
	let project: String
	let status: SessionProcessStatus

	var body: some View {
		let session = remote.session
		Section("Session") {
			LabeledContent("Project", value: project)
			if let changes = remote.project.pendingChanges?.summary { LabeledContent("Pending changes", value: changes) }
			if let branch = session.gitBranch { LabeledContent("Branch", value: branch) }
			LabeledContent("Agent") { ProviderIcon(provider: remote.agent, name: remote.agent?.displayName ?? session.provider) }
			if let cwd = session.cwd { LabeledContent("Folder", value: ToolDisplay.abbreviate(cwd)) }
			if let prompt = session.lastPrompt { LabeledContent("Last prompt", value: prompt) }
			if let ask = session.pendingAsk, ask != status.waitingReason { LabeledContent("Question", value: ask) }
			LabeledContent("Last activity") { RelativeTimeText(date: session.lastActivityAt ?? session.modified) }
		}
	}
}

/// The Mac the session is on: nearby or when it was last seen, asleep or on battery, the app running the session there,
/// and QuadNode's own hidden flag.
struct RemoteNodeSection: View {
	let remote: RemoteSession
	let isHidden: Bool

	var body: some View {
		Section("Mac") {
			LabeledContent("Name", value: remote.nodeName)
			LabeledContent("Connection") {
				if remote.isConnected {
					Text("Nearby")
				} else {
					TimelineView(.everyMinute) { context in
						Text("Last seen \(ElapsedText.text(since: remote.receivedAt, now: context.date)) ago")
					}
				}
			}
			if let power = remote.power?.statusText() {
				LabeledContent("Power", value: power)
			}
			if remote.isStatusCurrent, let app = remote.session.ownerApp {
				LabeledContent("App", value: (SessionProcessStatus.App(rawValue: app) ?? .unknown).displayName)
			}
			SessionFlagRows(isArchived: false, isHidden: isHidden)
		}
	}
}
