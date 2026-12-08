import SwiftUI
import QuadLink
import QuadModels

#if os(macOS)
	/// The sheet's body: waiting for the other Mac, why it can't move, or the folder and warnings of an offer it can.
	struct MoveSheetStatus: View {
		let workspace: Workspace
		let request: MoveRequest

		var body: some View {
			switch MoveSheetPhase(request: request, nodeLink: workspace.nodeLink) {
			case .waiting(let text):
				ProgressView { Text(text) }
					.progressViewStyle(.linear)
			case .blocked(let reason):
				Label(reason, systemImage: "exclamationmark.octagon")
					.fixedSize(horizontal: false, vertical: true)
			case .offered(let offer, let throughICloud):
				MoveFolderRow(workspace: workspace, request: request)
				MoveWarningsList(warnings: MoveWarning.list(offer: offer, destination: request.destination, bytes: offer.size, throughICloud: throughICloud), mac: request.nodeName)
			}
		}
	}

	/// The folder it would continue in, Choose Folder… (unless this Mac's own copy fixes it), and why there's none.
	struct MoveFolderRow: View {
		let workspace: Workspace
		let request: MoveRequest
		@State private var isChoosing = false

		var body: some View {
			VStack(alignment: .leading) {
				MoveFolderLine(workspace: workspace, request: request, isChoosing: $isChoosing)
				if let problem = request.folderProblem {
					Label(problem, systemImage: "folder.badge.questionmark")
						.foregroundStyle(.secondary)
						.fixedSize(horizontal: false, vertical: true)
				}
			}
			.fileImporter(isPresented: $isChoosing, allowedContentTypes: [.folder]) { result in
				if case .success(let folder) = result { Task { await workspace.chooseMoveFolder(folder) } }
			}
		}
	}

	/// The folder's path and Choose Folder….
	struct MoveFolderLine: View {
		let workspace: Workspace
		let request: MoveRequest
		@Binding var isChoosing: Bool

		var body: some View {
			LabeledContent("Folder") {
				HStack {
					if let destination = request.destination {
						Text(ToolDisplay.abbreviate(destination.folderPath))
							.lineLimit(1)
							.truncationMode(.middle)
							.help(destination.folderPath)
					}
					if request.destination?.existingFile == nil {
						Button("Choose Folder…") { isChoosing = true }
					}
				}
			}
		}
	}

	/// What to know before moving.
	struct MoveWarningsList: View {
		let warnings: [MoveWarning]
		let mac: String

		var body: some View {
			VStack(alignment: .leading) {
				ForEach(warnings, id: \.self) { warning in
					Label(warning.text(mac: mac), systemImage: warning.systemImage)
						.fixedSize(horizontal: false, vertical: true)
				}
			}
			.font(.callout)
			.foregroundStyle(.secondary)
		}
	}
#endif
