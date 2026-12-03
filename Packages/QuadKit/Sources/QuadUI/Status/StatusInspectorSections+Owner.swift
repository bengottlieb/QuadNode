import SwiftUI
import QuadSessions

/// The owning app and process (or the one that's gone).
struct OwnerSection: View {
	let status: SessionProcessStatus
	let desktopButton: ShowInDesktopAppButton
	/// Archived in the desktop app.
	var isArchived = false
	/// Hidden in QuadNode.
	var isHidden = false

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
				SessionFlagRows(isArchived: isArchived, isHidden: isHidden)
				desktopButton
			}
		} else if isArchived || isHidden {
			Section("Owner") {
				SessionFlagRows(isArchived: isArchived, isHidden: isHidden)
			}
		}
	}
}

/// Says the session is archived in the desktop app and/or hidden in QuadNode.
struct SessionFlagRows: View {
	let isArchived: Bool
	let isHidden: Bool

	var body: some View {
		if isArchived {
			LabeledContent("Desktop app", value: "Archived")
				.foregroundStyle(.secondary)
		}
		if isHidden {
			LabeledContent("QuadNode", value: "Hidden")
				.foregroundStyle(.secondary)
				.help("Hidden in QuadNode")
		}
	}
}
