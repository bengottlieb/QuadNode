import SwiftUI
import QuadSessions

#if os(macOS)
	/// New Session in Worktree…: the worktree's name (a fresh adjective-noun default), checked as the CLI and git would,
	/// with the branch and folder it makes; Start Session is off while the name has a problem or the folder isn't in a
	/// git repository.
	struct NewWorktreeSessionSheet: View {
		let workspace: Workspace
		let folder: URL
		@Environment(\.dismiss) private var dismiss
		@State private var target: WorktreeTarget?
		@State private var isResolved = false
		@State private var name = ""
		@ScaledMetric private var width = 440

		var body: some View {
			VStack(alignment: .leading) {
				Text("New Session in Worktree")
					.font(.headline)
				Text(ToolDisplay.abbreviate(folder.path(percentEncoded: false)))
					.foregroundStyle(.secondary)
					.lineLimit(1)
					.truncationMode(.middle)
				if let target {
					TextField("Worktree name", text: $name)
						.textFieldStyle(.roundedBorder)
						.onSubmit(start)
					WorktreeNameStatus(target: target, name: trimmedName)
				} else if isResolved {
					Label("This folder isn’t in a git repository.", systemImage: "exclamationmark.triangle")
						.foregroundStyle(.secondary)
				}
				HStack {
					Spacer()
					Button("Cancel", role: .cancel) { dismiss() }
						.keyboardShortcut(.cancelAction)
					Button("Start Session", action: start)
						.keyboardShortcut(.defaultAction)
						.disabled(!canStart)
				}
			}
			.padding()
			.frame(width: width)
			.fixedSize(horizontal: false, vertical: true)
			.task(id: folder) { await resolve() }
		}

		private var trimmedName: String { name.trimmingCharacters(in: .whitespaces) }

		private var canStart: Bool {
			guard let target else { return false }
			return target.problem(with: trimmedName) == nil
		}

		private func resolve() async {
			let folder = folder
			let resolved = await BlockingIO.run { WorktreeTarget.resolve(folder: folder) }
			target = resolved
			name = resolved?.suggestedName() ?? ""
			isResolved = true
		}

		private func start() {
			guard canStart, let target else { return }
			workspace.startSession(in: folder, worktree: trimmedName, target: target)
			dismiss()
		}
	}

	/// The name's problem, or the branch and folder the worktree gets.
	struct WorktreeNameStatus: View {
		let target: WorktreeTarget
		let name: String

		var body: some View {
			if let problem = target.problem(with: name) {
				Label(problem, systemImage: "exclamationmark.circle")
					.foregroundStyle(.failure)
			} else {
				VStack(alignment: .leading) {
					Label(WorktreeName.branch(for: name), systemImage: "arrow.triangle.branch")
					Label(ToolDisplay.abbreviate(target.folder(for: name).path(percentEncoded: false)), systemImage: "folder")
						.lineLimit(1)
						.truncationMode(.middle)
				}
				.foregroundStyle(.secondary)
			}
		}
	}
#endif
