#if os(macOS)
	import AppKit
	import SwiftUI
	import Testing
	import QuadLink
	import QuadModels
	import QuadSessions
	@testable import QuadUI

	/// Renders the remote control bar of a session another app has open on its Mac to PNGs for eyeballing: "Take Over"
	/// beside Send, and disabled with its reason beside the follow-only line. Skipped unless
	/// `QUADNODE_CONTROL_BAR_RENDER_DIR` names the output folder.
	@MainActor struct RemoteControlBarRenderTests {
		nonisolated static let outputDirectory = ProcessInfo.processInfo.environment["QUADNODE_CONTROL_BAR_RENDER_DIR"]

		@Test(.enabled(if: outputDirectory != nil)) func renderBars() async throws {
			try await render(RemoteTakeOverButtonTests.state(.notHosted, .available), to: "take-over-enabled.png")
			try await render(RemoteTakeOverButtonTests.state(.notHosted, .blocked(reason: "Session is working in Terminal")), to: "take-over-disabled.png")
		}

		private func render(_ state: SessionLiveState, to name: String) async throws {
			let (link, remote) = try WrapUpResponderTests.setUp(state)
			let workspace = Workspace(store: DemoSessionStore())
			let bar = RemoteControlBar(nodeLink: link, remote: remote, workspace: workspace, title: "Fix the flaky test")
			let host = NSHostingView(rootView: bar.frame(width: 640).background(Color(nsColor: .windowBackgroundColor)))
			let window = NSWindow(contentRect: NSRect(origin: .zero, size: host.fittingSize), styleMask: [.borderless], backing: .buffered, defer: false)
			window.contentView = host
			host.frame = NSRect(origin: .zero, size: host.fittingSize)
			host.layoutSubtreeIfNeeded()
			let bitmap = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
			host.cacheDisplay(in: host.bounds, to: bitmap)
			let data = try #require(bitmap.representation(using: .png, properties: [:]))
			try data.write(to: URL(filePath: try #require(Self.outputDirectory)).appending(path: name))
		}
	}
#endif
