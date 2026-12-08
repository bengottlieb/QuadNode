import SwiftUI

/// The newest unanswered box's choices where they can answer it: clicking one sends its label as the next prompt
/// (`WrapUpResponder`). Off while the responder says so or a tracked choice is on its way; once it has arrived the box
/// stays off (the prompt shows in the transcript). Under them: where a choice goes, and why one didn't go through.
struct WrapUpChoiceButtons: View {
	let labels: [String]
	let responder: WrapUpResponder
	@State private var sentID: UUID?

	var body: some View {
		let progress = sentID.flatMap(responder.status)
		VStack(alignment: .leading) {
			HStack {
				ForEach(Array(labels.enumerated()), id: \.offset) { index, label in
					WrapUpChoiceButton(label: label, isPrimary: index == 0) { sentID = responder.send(label) }
				}
				if progress == .sending { ProgressView().controlSize(.small) }
			}
			.disabled(!responder.isEnabled || progress == .sending || progress == .sent)
			if let caption = responder.caption {
				Text(caption)
					.font(.caption)
					.foregroundStyle(.secondary)
			}
			if case .problem(let problem)? = progress {
				Label(problem, systemImage: "exclamationmark.triangle")
					.font(.caption)
					.foregroundStyle(.secondary)
			}
		}
	}
}

/// One choice; the first is the prominent one, as in the desktop app.
struct WrapUpChoiceButton: View {
	let label: String
	let isPrimary: Bool
	let action: () -> Void

	var body: some View {
		if isPrimary {
			Button(label, action: action).buttonStyle(.borderedProminent).buttonBorderShape(.capsule)
		} else {
			Button(label, action: action).buttonStyle(.bordered).buttonBorderShape(.capsule)
		}
	}
}
