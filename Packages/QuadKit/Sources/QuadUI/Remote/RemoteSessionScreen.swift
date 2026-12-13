import SwiftUI
import SharedSettings
import QuadSessions

/// A session on another Mac, read-only: which Mac and whether it's nearby, its status and current activity, what it
/// waits for, its project, branch, agent, last prompt and usage. Shown in place of its transcript while there's no copy
/// of it here (`RemoteTranscriptScreen`).
struct RemoteSessionScreen: View {
	let session: SessionSummary
	let remote: RemoteSession
	let workspace: Workspace
	/// Where the transcript is; by default, on that Mac.
	var note: String?
	@Setting(HidesTitleTagsSetting.self) private var hidesTitleTags

	var body: some View {
		TimelineView(.periodic(from: .now, by: 1)) { context in
			let status = workspace.status(for: session)
			Form {
				Section {
					Text(session.displayTitle.sessionTitle(hidingTags: hidesTitleTags))
						.font(.title2.weight(.semibold))
					Label(note ?? "The transcript is on \(remote.nodeName).", systemImage: "doc.text")
						.foregroundStyle(.secondary)
				}
				RemoteStatusSections(status: status, remote: remote, now: context.date)
				RemoteSessionSection(remote: remote, project: workspace.project(for: session).displayName, status: status)
				RemoteNodeSection(remote: remote, isHidden: session.isHidden)
				UsageSection(status: status)
			}
			.formStyle(.grouped)
		}
		.navigationTitle(session.displayTitle.sessionTitle(hidingTags: hidesTitleTags))
		.sessionWindowSubtitle(remote.nodeName, workspace: workspace, session: session)
	}
}

/// The status inspector's form for a session on another Mac: the sections of `StatusForm` that mean something there
/// (no owner process, processes, subagent or background task details).
struct RemoteStatusForm: View {
	let status: SessionProcessStatus
	let remote: RemoteSession
	let isHidden: Bool
	let now: Date

	var body: some View {
		Form {
			RemoteStatusSections(status: status, remote: remote, now: now)
			RemoteNodeSection(remote: remote, isHidden: isHidden)
			UsageSection(status: status)
		}
		.formStyle(.grouped)
	}
}
