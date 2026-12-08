import SwiftUI
import QuadLink

/// The newest unanswered box's choices on a session on another Mac: clicking one sends its label there as the next
/// prompt (`WrapUpResponder`). Off while a turn runs there or a choice is on its way; once that Mac has it the box
/// stays off (the prompt shows in the transcript when its lines arrive). Under them: why a choice didn't go through.
/// Where it goes (continuing the session in QuadNode there) is the remote composer's caption, just below.
struct WrapUpChoiceButtons: View {
	let labels: [String]
	let responder: WrapUpResponder
	@State private var sentID: UUID?

	var body: some View {
		let status = sentID.flatMap(responder.status)
		VStack(alignment: .leading) {
			HStack {
				ForEach(Array(labels.enumerated()), id: \.offset) { index, label in
					WrapUpChoiceButton(label: label, isPrimary: index == 0) { sentID = responder.send(label) }
				}
				if status == .sending { ProgressView().controlSize(.small) }
			}
			.disabled(responder.isTurnRunning || status == .sending || status == .done)
			if let problem = RemoteControlText.problem(status, nodeName: responder.nodeName) {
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
