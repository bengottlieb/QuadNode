import SwiftUI

/// Multi-line prompt field in a rounded, hairline-bordered box with its controls inside, like the desktop app's.
/// ⌘↩ sends; while a turn runs, Stop interrupts it. `accessory` sits between the field and Stop. The CLI's suggested
/// next prompt shows as the empty field's placeholder and Tab fills it in (`ComposerSuggestion`). Used by hosted
/// sessions (`ComposerView`) and by sessions controlled on another Mac (`RemoteControlPanel`).
struct PromptComposer<Accessory: View>: View {
	@Binding var draft: String
	let isTurnRunning: Bool
	var suggestion: String? = nil
	let canSend: Bool
	let send: () -> Void
	let stop: () -> Void
	@ViewBuilder let accessory: Accessory
	@ScaledMetric private var cornerRadius = 12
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
				}
			#endif
			accessory
			if isTurnRunning {
				Button("Stop", systemImage: "stop.circle.fill", action: stop)
					.keyboardShortcut(".", modifiers: .command)
			}
			Button("Send", systemImage: "arrow.up.circle.fill", action: send)
				.keyboardShortcut(.return, modifiers: .command)
				.disabled(!canSend)
		}
		.labelStyle(.iconOnly)
		.imageScale(.large)
		.buttonStyle(.borderless)
		.padding(fieldPadding)
		.background(.background, in: .rect(cornerRadius: cornerRadius))
		.overlay(RoundedRectangle(cornerRadius: cornerRadius).strokeBorder(.separator))
		.padding()
	}
}
