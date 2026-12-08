import SwiftUI
import QuadLink
import QuadModels

#if os(macOS)
	/// Presents `MoveSessionSheet` for `workspace.moveRequest` (Move to this Mac…, Reclaim…).
	struct MoveSessionSheets: ViewModifier {
		@Bindable var workspace: Workspace

		func body(content: Content) -> some View {
			content.sheet(item: $workspace.moveRequest) { request in
				MoveSessionSheet(workspace: workspace, key: request.key)
			}
		}
	}

	/// Move to This Mac (also Reclaim): from which Mac to this one, the folder it continues in, and what to know first,
	/// once the other Mac answered; Move / Cancel. Its task holds the follow and asks (`Workspace.runMoveRequest`).
	struct MoveSessionSheet: View {
		let workspace: Workspace
		let key: TranscriptFollowKey
		@Environment(\.dismiss) private var dismiss
		@ScaledMetric private var width = 480

		var body: some View {
			VStack(alignment: .leading) {
				if let request = workspace.moveRequest, request.key == key {
					MoveSheetHeader(request: request, thisMac: workspace.nodeLink?.node?.name ?? "This Mac")
					Divider()
					MoveSheetStatus(workspace: workspace, request: request)
				}
				Spacer(minLength: 0)
				HStack {
					Spacer()
					Button("Cancel", role: .cancel) { dismiss() }
						.keyboardShortcut(.cancelAction)
					Button("Move") { workspace.confirmMoveRequest() }
						.keyboardShortcut(.defaultAction)
						.disabled(!canMove)
				}
			}
			.padding()
			.frame(width: width)
			.fixedSize(horizontal: false, vertical: true)
			.task(id: key) { await workspace.runMoveRequest(key) }
		}

		private var canMove: Bool {
			guard let request = workspace.moveRequest, let id = request.moveID, request.destination != nil else { return false }
			guard case .offered(let offer)? = workspace.nodeLink?.incomingMoves[id]?.status else { return false }
			return offer.availability == .available
		}
	}

	/// The title, the session, and from where to where.
	struct MoveSheetHeader: View {
		let request: MoveRequest
		let thisMac: String

		var body: some View {
			VStack(alignment: .leading) {
				Text("Move to This Mac")
					.font(.headline)
				Text(request.title)
					.foregroundStyle(.secondary)
					.lineLimit(2)
				Label("From \(request.nodeName) to \(thisMac)", systemImage: "arrow.right")
					.font(.callout)
			}
		}
	}
#endif
