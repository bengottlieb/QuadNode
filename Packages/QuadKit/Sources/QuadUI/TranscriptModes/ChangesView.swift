import SwiftUI
import QuadModels

/// Changes mode: every edit grouped by file, each labelled with the turn that made it (click to show that turn).
struct ChangesView: View {
	let files: [FileChanges]
	let jump: (String) -> Void

	var body: some View {
		if files.isEmpty {
			ContentUnavailableView("No Changes", systemImage: TranscriptMode.changes.systemImage, description: Text("No files were edited in this session."))
		} else {
			ScrollView {
				LazyVStack(alignment: .leading) {
					ForEach(files) { file in
						FileChangesSection(file: file, jump: jump)
					}
				}
				.padding()
			}
		}
	}
}

struct FileChangesSection: View {
	let file: FileChanges
	let jump: (String) -> Void

	var body: some View {
		VStack(alignment: .leading) {
			HStack(alignment: .firstTextBaseline) {
				Label(URL(filePath: file.path).lastPathComponent, systemImage: "doc.text")
					.font(.headline)
				Text(ToolDisplay.abbreviate(file.path))
					.font(.caption)
					.foregroundStyle(.secondary)
					.lineLimit(1)
					.truncationMode(.head)
				Spacer()
				Text("+\(file.added)").foregroundStyle(.diffAdded)
				Text("−\(file.removed)").foregroundStyle(.diffRemoved)
			}
			.font(.callout.monospaced())
			ForEach(file.changes) { change in
				FileChangeView(path: file.path, change: change, jump: jump)
			}
		}
		.padding(.bottom)
	}
}

struct FileChangeView: View {
	let path: String
	let change: FileChanges.Change
	let jump: (String) -> Void

	var body: some View {
		VStack(alignment: .leading) {
			HStack {
				Button(change.turnNumber > 0 ? "Turn \(change.turnNumber)" : "Before the first prompt") { jump(change.turnId) }
					.transcriptLinkButtonStyle()
					.help("Show this turn in the Compact view")
				Text(change.toolName).foregroundStyle(.secondary)
			}
			.font(.caption)
			DiffView(fileDiff: FileDiff(path: path, diff: change.diff), showsHeader: false)
		}
	}
}
