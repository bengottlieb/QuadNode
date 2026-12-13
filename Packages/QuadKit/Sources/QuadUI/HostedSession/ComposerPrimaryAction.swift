import SwiftUI

/// The composer's one trailing button: Send by default; a remote session's composer puts Take Over or Move to this
/// Mac… there instead (`ComposerPrimaryAction+Remote`). Send shows only its icon; the others show their title too.
struct ComposerPrimaryAction {
	var title: String
	var systemImage: String
	var isEnabled = true
	var isInProgress = false
	var showsTitle = true
	var help: String
	let action: () -> Void

	static func send(isEnabled: Bool, help: String = "Send the message (⌘↩).", action: @escaping () -> Void) -> ComposerPrimaryAction {
		ComposerPrimaryAction(title: "Send", systemImage: "arrow.up.circle.fill", isEnabled: isEnabled, showsTitle: false, help: help, action: action)
	}
}

/// Draws a `ComposerPrimaryAction` in the composer's borderless style; ⌘↩ triggers it.
struct ComposerPrimaryButton: View {
	let primary: ComposerPrimaryAction

	var body: some View {
		// A disabled NSControl gets no tooltip: the button ignores the mouse and its container carries the tooltip.
		HStack {
			Button(action: primary.action) {
				ComposerPrimaryLabel(primary: primary)
			}
			.keyboardShortcut(.return, modifiers: .command)
			.disabled(!primary.isEnabled)
			.allowsHitTesting(primary.isEnabled)
		}
		.contentShape(Rectangle())
		.help(primary.help)
	}
}

private struct ComposerPrimaryLabel: View {
	let primary: ComposerPrimaryAction

	var body: some View {
		let label = Label {
			Text(primary.title)
		} icon: {
			ComposerPrimaryIcon(systemImage: primary.systemImage, isInProgress: primary.isInProgress)
		}
		if primary.showsTitle {
			label.labelStyle(.titleAndIcon)
		} else {
			label.labelStyle(.iconOnly)
		}
	}
}

private struct ComposerPrimaryIcon: View {
	let systemImage: String
	let isInProgress: Bool

	var body: some View {
		if isInProgress {
			ProgressView().controlSize(.small)
		} else {
			Image(systemName: systemImage)
		}
	}
}
