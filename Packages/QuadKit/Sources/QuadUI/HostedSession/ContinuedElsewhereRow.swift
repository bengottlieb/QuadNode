import SwiftUI

/// Shown above the composer when the session guard refused a prompt because another app added
/// turns to this session since QuadNode loaded it (it names that app when it still has the session open).
/// The unsent message is back in the composer.
struct ContinuedElsewhereRow: View {
	let workspace: Workspace
	let hosted: HostedSession
	@State private var isWorking = false
	@ScaledMetric private var cornerRadius = 10

	var body: some View {
		HStack {
			Label {
				VStack(alignment: .leading) {
					Text(OpenElsewhereText.continuedElsewhere(by: workspace.status(for: hosted).otherOwners.first?.app))
						.font(.headline)
					Text(hosted.fold.blockedPrompt?.reason ?? "")
						.font(.callout)
						.foregroundStyle(.secondary)
						.fixedSize(horizontal: false, vertical: true)
				}
			} icon: {
				Image(systemName: "arrow.triangle.2.circlepath")
					.foregroundStyle(.orange)
			}
			Spacer()
			#if os(macOS)
				Button("Fork", systemImage: "arrow.triangle.branch") { perform { await workspace.forkHostedSession(hosted) } }
					.help("Continue in a new session, leaving this session as it is")
				Button("Reload", systemImage: "arrow.clockwise") { perform { await workspace.reloadHostedSession(hosted) } }
					.buttonStyle(.borderedProminent)
					.help("Restart the agent on the saved transcript")
			#endif
		}
		.disabled(isWorking)
		.padding()
		.background(.regularMaterial, in: .rect(cornerRadius: cornerRadius))
		.overlay(RoundedRectangle(cornerRadius: cornerRadius).strokeBorder(.orange.opacity(0.6)))
		.padding(.horizontal)
	}

	private func perform(_ action: @escaping @MainActor () async -> Void) {
		isWorking = true
		Task {
			await action()
			isWorking = false
		}
	}
}
