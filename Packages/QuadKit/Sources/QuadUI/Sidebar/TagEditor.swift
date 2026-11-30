import SwiftUI
import QuadSessions

/// Adds and removes a session's tags: a checkbox per known tag, plus a field for a new one.
struct TagEditor: View {
	let session: SessionSummary
	let metadata: SessionMetadataStore
	@Environment(\.dismiss) private var dismiss
	/// Fixed when the sheet opens (plus tags added here), so unchecking a tag's last use doesn't remove its row.
	@State private var offered: [String] = []
	@State private var newTag = ""

	var body: some View {
		Form {
			Section {
				ForEach(offered, id: \.self) { tag in
					Toggle(tag, isOn: isTagged(tag))
				}
				TextField("New tag", text: $newTag)
					.onSubmit(addNewTag)
			} header: {
				Text("Tags for “\(session.displayTitle)”")
					.lineLimit(1)
			}
		}
		.formStyle(.grouped)
		.toolbar {
			ToolbarItem(placement: .confirmationAction) {
				Button("Done") {
					addNewTag()
					dismiss()
				}
			}
		}
		.onAppear { offered = metadata.allTags }
	}

	private func isTagged(_ tag: String) -> Binding<Bool> {
		Binding { metadata.tags(for: session.id).contains(tag) } set: { isOn in
			var tags = metadata.tags(for: session.id)
			if isOn { tags.insert(tag) } else { tags.remove(tag) }
			metadata.setTags(tags, for: session.id)
		}
	}

	private func addNewTag() {
		let tag = newTag.trimmingCharacters(in: .whitespacesAndNewlines)
		newTag = ""
		guard !tag.isEmpty else { return }
		if !offered.contains(tag) { offered.append(tag) }
		isTagged(tag).wrappedValue = true
	}
}
