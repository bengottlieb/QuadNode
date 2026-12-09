import SwiftUI

#if os(macOS)
	/// Which New Session command asked for a folder.
	public enum NewSessionKind: Sendable, Hashable {
		/// New Session: the session works in the chosen folder.
		case plain
		/// New Session in Worktree…: the folder picks the repository; `NewWorktreeSessionSheet` asks for the worktree's name.
		case worktree
	}

	/// The folder picker behind New Session and New Session in Worktree… (one picker, so the two don't compete for the
	/// window), then the worktree sheet for the latter. Setting `request` shows the picker.
	public struct NewSessionPicker: ViewModifier {
		let workspace: Workspace
		@Binding var request: NewSessionKind?
		/// The kind being picked for, kept after the picker clears `request`.
		@State private var kind = NewSessionKind.plain
		@State private var worktreeFolder: PickedFolder?

		public init(workspace: Workspace, request: Binding<NewSessionKind?>) {
			self.workspace = workspace
			_request = request
		}

		public func body(content: Content) -> some View {
			content
				.onChange(of: request) { if let request { kind = request } }
				.fileImporter(isPresented: isPicking, allowedContentTypes: [.folder]) { result in
					guard case .success(let folder) = result else { return }
					switch kind {
					case .plain: workspace.startSession(in: folder)
					case .worktree: worktreeFolder = PickedFolder(url: folder)
					}
				}
				.fileDialogMessage((request ?? kind) == .worktree ? "Choose a folder in the git repository to start the worktree from" : "Choose the folder the new session works in")
				.fileDialogConfirmationLabel((request ?? kind) == .worktree ? "Choose" : "Start Session")
				.sheet(item: $worktreeFolder) { picked in
					NewWorktreeSessionSheet(workspace: workspace, folder: picked.url)
				}
		}

		private var isPicking: Binding<Bool> {
			Binding { request != nil } set: { if !$0 { request = nil } }
		}
	}

	struct PickedFolder: Identifiable {
		let url: URL
		var id: URL { url }
	}
#endif
