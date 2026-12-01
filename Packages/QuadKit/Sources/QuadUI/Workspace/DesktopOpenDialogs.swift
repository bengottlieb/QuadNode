import SwiftUI
import QuadSessions

/// One presentation site for desktop-opening actions from menus, the toolbar and the transcript.
struct DesktopOpenDialogs: ViewModifier {
	let workspace: Workspace
	@Environment(\.openURL) private var openURL

	func body(content: Content) -> some View {
		content
			.confirmationDialog("Choose a Desktop Profile", isPresented: Binding {
				!workspace.desktopChoices.isEmpty
			} set: { if !$0 { workspace.desktopChoices = [] } }, titleVisibility: .visible, presenting: workspace.desktopChoices) { choices in
				ForEach(choices, id: \.self) { choice in
					Button(label(for: choice, in: choices)) { open(choice) }
				}
				Button("Cancel", role: .cancel) {}
			}
			.alert("Couldn’t Open Session", isPresented: Binding {
				workspace.desktopOpenError != nil
			} set: { if !$0 { workspace.desktopOpenError = nil } }, presenting: workspace.desktopOpenError) { _ in
				Button("OK") {}
			} message: { reason in
				Text(reason)
			}
	}

	private func label(for choice: DesktopAppLink.Destination, in choices: [DesktopAppLink.Destination]) -> String {
		guard let name = choice.profileDirectory?.lastPathComponent else { return choice.url.lastPathComponent }
		if choices.count(where: { $0.profileDirectory?.lastPathComponent == name }) > 1 {
			return "\(name) · \(choice.url.lastPathComponent)"
		}
		return name
	}

	private func open(_ choice: DesktopAppLink.Destination) {
		#if os(macOS)
			if choice.profileDirectory != nil {
				Task {
					do { try await DesktopAppOpener.open(choice) }
					catch { workspace.desktopOpenError = error.localizedDescription }
				}
				return
			}
		#endif
		workspace.openDesktopLink(choice.url, openURL: openURL)
	}
}
