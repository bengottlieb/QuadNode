import SwiftUI
import QuadSessions

/// "Delete Session…": asks to confirm (for `workspace.deleteRequest`) from the row menu or the Session menu; disabled
/// while the session can't be deleted (`Workspace.canDelete(_:)`).
struct DeleteSessionButton: View {
	let workspace: Workspace
	let session: SessionSummary?

	var body: some View {
		Button("Delete Session…", systemImage: "trash", role: .destructive) {
			workspace.deleteRequest = session
		}
		.disabled(!(session.map(workspace.canDelete) ?? false))
	}
}

/// One presentation site for the Delete Session confirmation and its failure.
struct DeleteSessionDialogs: ViewModifier {
	@Bindable var workspace: Workspace

	func body(content: Content) -> some View {
		content
			.alert(workspace.deleteRequest?.displayTitle ?? "", isPresented: isPresented(\.deleteRequest), presenting: workspace.deleteRequest) { session in
				Button("Move to Trash", role: .destructive) {
					Task { await workspace.delete(session) }
				}
				Button("Cancel", role: .cancel) {}
			} message: { _ in
				Text("The session's transcript will be moved to the Trash.")
			}
			.alert("Couldn't Delete Session", isPresented: isPresented(\.deleteError), presenting: workspace.deleteError) { _ in
				Button("OK") {}
			} message: { reason in
				Text(reason)
			}
	}

	private func isPresented<Value>(_ keyPath: ReferenceWritableKeyPath<Workspace, Value?>) -> Binding<Bool> {
		Binding { workspace[keyPath: keyPath] != nil } set: { if !$0 { workspace[keyPath: keyPath] = nil } }
	}
}
