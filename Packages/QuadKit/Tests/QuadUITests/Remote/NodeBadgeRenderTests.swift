#if os(macOS)
	import AppKit
	import SwiftUI
	import Testing
	import QuadModels
	import QuadSessions
	@testable import QuadUI

	/// Renders `NodeBadge`s (no colour, orange, and the low-contrast palette colours; connected and not) on light and dark
	/// backgrounds to one PNG for eyeballing. Skipped unless `QUADNODE_BADGE_RENDER_DIR` names the output folder.
	@MainActor struct NodeBadgeRenderTests {
		nonisolated static let outputDirectory = ProcessInfo.processInfo.environment["QUADNODE_BADGE_RENDER_DIR"]

		static let badges: [(NodeColor?, Bool)] = [(nil, true), (nil, false), (.orange, true), (.orange, false), (.yellow, true), (.mint, true), (.brown, true)]

		@Test(.enabled(if: outputDirectory != nil)) func renderBadges() throws {
			let view = VStack(spacing: 0) {
				BadgeRow(scheme: .light)
				BadgeRow(scheme: .dark)
			}
			let renderer = ImageRenderer(content: view)
			renderer.scale = 2
			let image = try #require(renderer.cgImage)
			let data = try #require(NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]))
			let folder = URL(filePath: try #require(Self.outputDirectory))
			try data.write(to: folder.appending(path: "node-badges.png"))
		}
	}

	/// One row of the badges in `scheme`, on that scheme's window background.
	private struct BadgeRow: View {
		let scheme: ColorScheme

		var body: some View {
			HStack {
				ForEach(NodeBadgeRenderTests.badges.indices, id: \.self) { index in
					let (color, connected) = NodeBadgeRenderTests.badges[index]
					NodeBadge(remote: RemoteFixtures.remote(name: "\(color?.displayName ?? "None")\(connected ? "" : " off")", color: color, connected: connected))
				}
			}
			.padding()
			.background(scheme == .dark ? Color(white: 0.16) : Color(white: 0.96))
			.environment(\.colorScheme, scheme)
		}
	}

	extension RemoteFixtures {
		static func remote(name: String, color: NodeColor?, connected: Bool) -> RemoteSession {
			let snapshotNode = node(sessions: [session("a")], connected: connected)
			var remote = RemoteSession.summaries(from: [snapshotNode], now: .now)[0].remote!
			remote.node = NodeInfo(id: "studio", name: name, appVersion: "1.0", color: color)
			return remote
		}
	}
#endif
