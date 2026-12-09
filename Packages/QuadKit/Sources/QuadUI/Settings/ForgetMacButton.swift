import SwiftUI
import QuadLink
import QuadModels

/// "Forget This Mac…" for another Mac that isn't connected (`NodeLink.forget(nodeID:)`), after a confirmation that
/// says whether it may come back from iCloud (only while iCloud is off here, since then its record isn't deleted).
struct ForgetMacButton: View {
	let nodeLink: NodeLink
	let remote: RemoteNode
	@State private var isConfirming = false

	var body: some View {
		Button("Forget This Mac…") { isConfirming = true }
			.confirmationDialog(title, isPresented: $isConfirming, titleVisibility: .visible) {
				Button("Forget", role: .destructive) {
					let id = remote.id
					Task { await nodeLink.forget(nodeID: id) }
				}
			} message: {
				Text(message)
			}
	}

	private var title: String {
		let name = remote.snapshot.node.name
		return name.isEmpty ? "Forget this Mac?" : "Forget \(name)?"
	}

	private var message: String {
		let text = "Its sessions disappear from this Mac’s lists. If it runs QuadNode again it will reappear."
		return nodeLink.cloudState == .on ? text : text + " iCloud is off here, so it may also come back from iCloud later."
	}
}
