import SwiftUI

/// Multi-line prompt field in a rounded, hairline-bordered box with its controls inside, like the desktop app's.
/// ⌘↩ sends (or does what `primary` puts in Send's place); while a turn runs, Stop interrupts it. `accessory` sits between the field and Stop. The CLI's suggested
/// next prompt shows as the empty field's placeholder and Tab fills it in (`ComposerSuggestion`). Used by hosted
/// sessions (`ComposerView`) and by sessions controlled on another Mac (`RemoteControlPanel`).
struct PromptComposer<Accessory: View>: View {
	@Binding var draft: String
	let isTurnRunning: Bool
	var suggestion: String? = nil
	/// In place of Send (`ComposerPrimaryAction`); nil is Send.
	var primary: ComposerPrimaryAction? = nil
	let canSend: Bool
	let send: () -> Void
	let stop: () -> Void
	@ViewBuilder let accessory: Accessory
	@ScaledMetric private var fieldPadding = 10

	var body: some View {
		let shown = ComposerSuggestion.shown(suggestion, draft: draft, isTurnRunning: isTurnRunning)
		HStack(alignment: .bottom) {
			TextField("Message the agent", text: $draft, prompt: Text(shown ?? "Message the agent"), axis: .vertical)
				.lineLimit(1...10)
				.textFieldStyle(.plain)
				.padding(.vertical, fieldPadding / 2)
				.onKeyPress(.tab) {
					guard let shown else { return .ignored }
					draft = shown
					return .handled
				}
			#if os(iOS)
				if let shown {
					Button("Use Suggestion", systemImage: "text.append") { draft = shown }
						.help("Put the suggested prompt in the field.")
				}
			#endif
			accessory
			if isTurnRunning {
				Button("Stop", systemImage: "stop.circle.fill", action: stop)
					.keyboardShortcut(".", modifiers: .command)
					.help("Stop the agent’s turn (⌘.).")
			}
			ComposerPrimaryButton(primary: primary ?? .send(isEnabled: canSend, action: send))
		}
		.labelStyle(.iconOnly)
		.imageScale(.large)
		.buttonStyle(.borderless)
		.padding(fieldPadding)
		.cardSurface()
		.padding()
	}
}
