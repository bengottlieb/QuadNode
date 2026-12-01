import SwiftUI
import QuadSessions

#if os(macOS)
	/// "Continue in QuadNode": asks to open `session` here alongside the app that has it (see `TakeOverAlerts`); disabled
	/// with the reason as its tooltip when it can't.
	public struct TakeOverButton: View {
		let workspace: Workspace
		let session: SessionSummary?

		public init(workspace: Workspace, session: SessionSummary?) {
			self.workspace = workspace
			self.session = session
		}

		public var body: some View {
			let blocker = session.map(workspace.takeOverBlocker(for:)) ?? .notOwnedElsewhere
			let tip = blocker?.message ?? "Open this session in QuadNode too — whoever sends the next message continues it"
			// A disabled NSControl gets no tooltip: the button ignores the mouse and its container carries the tooltip.
			HStack {
				Button("Continue in QuadNode", systemImage: "arrow.right.circle") {
					workspace.takeOverRequest = session
				}
				.disabled(blocker != nil)
				.allowsHitTesting(blocker == nil)
			}
			.contentShape(Rectangle())
			.help(tip)
		}
	}

	/// Under a session another app has open: why it can't be continued here (if so) and the Continue in QuadNode button.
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
				ShowInDesktopAppButton(url: workspace.desktopAppURL(for: session))
				TakeOverButton(workspace: workspace, session: session)
					.buttonStyle(.borderedProminent)
			}
			.padding()
			.background(.bar)
		}
	}

	/// Why Continue in QuadNode is disabled; a link to the guard's Settings when installing the guard fixes it.
	struct TakeOverBlockerCaption: View {
		let blocker: TakeOverBlocker

		var body: some View {
			if blocker == .guardNotInstalled {
				OpenSettingsLink(title: blocker.message, target: .sessionGuard)
			} else {
				Label(blocker.message, systemImage: "info.circle")
					.foregroundStyle(.secondary)
			}
		}
	}

	/// The Continue in QuadNode confirmation (for `workspace.takeOverRequest`) and the refusal when the final check fails.
	struct TakeOverAlerts: ViewModifier {
		@Bindable var workspace: Workspace

		func body(content: Content) -> some View {
			content
				.alert("Continue in QuadNode?", isPresented: isPresented(\.takeOverRequest), presenting: workspace.takeOverRequest) { session in
					Button("Continue Here") {
						Task { await workspace.takeOver(session) }
					}
					Button("Cancel", role: .cancel) {}
				} message: { session in
					Text("QuadNode opens “\(session.displayTitle)” alongside \(ownerName(of: session)). Whoever sends the next message continues it; the other side's next message is refused until it reloads.")
				}
				.alert("Can't Continue in QuadNode", isPresented: isPresented(\.takeOverRefusal), presenting: workspace.takeOverRefusal) { _ in
					Button("OK") {}
				} message: { reason in
					Text(reason)
				}
		}

		private func ownerName(of session: SessionSummary) -> String {
			let app = workspace.status(for: session).owner?.app ?? .unknown
			return app == .unknown ? "the other app" : "the \(app.displayName)"
		}

		private func isPresented<Value>(_ keyPath: ReferenceWritableKeyPath<Workspace, Value?>) -> Binding<Bool> {
			Binding { workspace[keyPath: keyPath] != nil } set: { if !$0 { workspace[keyPath: keyPath] = nil } }
		}
	}
#endif
