import SwiftUI
import QuadSessions

#if os(macOS)
	/// Asks to take over `session` (see `TakeOverAlerts`); disabled with the reason as its tooltip when it can't.
	public struct TakeOverButton: View {
		let workspace: Workspace
		let session: SessionSummary?

		public init(workspace: Workspace, session: SessionSummary?) {
			self.workspace = workspace
			self.session = session
		}

		public var body: some View {
			let blocker = session.map(workspace.takeOverBlocker(for:)) ?? .notOwnedElsewhere
			Button("Take Over", systemImage: "arrow.right.circle") {
				workspace.takeOverRequest = session
			}
			.disabled(blocker != nil)
			.help(blocker?.message ?? "Continue this conversation in QuadNode")
		}
	}

	/// Under a session another app owns: why it can't be taken over (if so) and the Take Over button.
	struct TakeOverBar: View {
		let workspace: Workspace
		let session: SessionSummary

		var body: some View {
			HStack {
				if let blocker = workspace.takeOverBlocker(for: session) {
					TakeOverBlockerCaption(blocker: blocker)
						.font(.callout)
				}
				Spacer()
				TakeOverButton(workspace: workspace, session: session)
					.buttonStyle(.borderedProminent)
			}
			.padding()
			.background(.bar)
		}
	}

	/// Why Take Over is disabled; a link to the guard's Settings when installing the guard fixes it.
	struct TakeOverBlockerCaption: View {
		let blocker: TakeOverBlocker

		var body: some View {
			if blocker == .guardNotInstalled {
				OpenSettingsLink(title: blocker.message, target: .conversationGuard)
			} else {
				Label(blocker.message, systemImage: "info.circle")
					.foregroundStyle(.secondary)
			}
		}
	}

	/// The Take Over confirmation (for `workspace.takeOverRequest`) and the refusal when the final check fails.
	struct TakeOverAlerts: ViewModifier {
		@Bindable var workspace: Workspace

		func body(content: Content) -> some View {
			content
				.alert("Take Over This Session?", isPresented: isPresented(\.takeOverRequest), presenting: workspace.takeOverRequest) { session in
					Button("Take Over") {
						Task { await workspace.takeOver(session) }
					}
					Button("Cancel", role: .cancel) {}
				} message: { session in
					Text("QuadNode will continue “\(session.displayTitle)”. The \(ownerName(of: session)) keeps running, but it will refuse new prompts in this conversation and ask to reload.")
				}
				.alert("Can't Take Over", isPresented: isPresented(\.takeOverRefusal), presenting: workspace.takeOverRefusal) { _ in
					Button("OK") {}
				} message: { reason in
					Text(reason)
				}
		}

		private func ownerName(of session: SessionSummary) -> String {
			let app = workspace.status(for: session).owner?.app ?? .unknown
			return app == .unknown ? "other app" : "\(app.displayName)’s window"
		}

		private func isPresented<Value>(_ keyPath: ReferenceWritableKeyPath<Workspace, Value?>) -> Binding<Bool> {
			Binding { workspace[keyPath: keyPath] != nil } set: { if !$0 { workspace[keyPath: keyPath] = nil } }
		}
	}
#endif
