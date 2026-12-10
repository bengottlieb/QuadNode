#if os(macOS)
	import SwiftUI
	import QuadSessions
	import SharedSettings

	/// One session needing you: title, the Mac's capsule for another Mac's session, why it needs you, and its project.
	struct MenuBarSessionRow: View {
		let session: SessionSummary
		let workspace: Workspace
		let open: () -> Void
		@Setting(HidesTitleTagsSetting.self) private var hidesTitleTags
		@State private var isHovered = false
		@ScaledMetric private var cornerRadius = 6

		var body: some View {
			Button(action: open) {
				VStack(alignment: .leading) {
					HStack(alignment: .firstTextBaseline) {
						Text(session.displayTitle.sessionTitle(hidingTags: hidesTitleTags))
							.lineLimit(1)
						Spacer(minLength: 0)
						if let remote = session.remote {
							NodeBadge(remote: remote)
						}
					}
					Text(workspace.menuBarReason(for: session))
						.font(.callout)
						.foregroundStyle(.needsYou)
						.lineLimit(2)
					Label(workspace.project(for: session).displayName, systemImage: "folder")
						.font(.caption)
						.foregroundStyle(.secondary)
						.lineLimit(1)
				}
				.frame(maxWidth: .infinity, alignment: .leading)
				.padding(.vertical, cornerRadius / 2)
				.padding(.horizontal, cornerRadius)
				.background(isHovered ? AnyShapeStyle(.quaternary) : AnyShapeStyle(.clear), in: .rect(cornerRadius: cornerRadius))
				.contentShape(.rect)
			}
			.buttonStyle(.plain)
			.onHover { isHovered = $0 }
		}
	}
#endif
