#if os(macOS)
	import AppKit
	import SwiftUI
	import Testing
	@testable import QuadUI

	/// Renders `ConstellationIcon` states to PNGs for eyeballing. Skipped unless `QUADNODE_ICON_RENDER_DIR` names the
	/// output folder (e.g. `docs/icon-concepts`).
	@MainActor struct ConstellationRenderTests {
		nonisolated static let outputDirectory = ProcessInfo.processInfo.environment["QUADNODE_ICON_RENDER_DIR"]

		@Test(.enabled(if: outputDirectory != nil)) func renderStates() throws {
			let busy: [ConstellationNode] = [.needsYou, .working, .working, .idle]
			try render(ConstellationIcon(), named: "constellation-idle")
			try render(ConstellationIcon(nodes: busy, time: 0.5), named: "constellation-working-waiting")
			try render(ConstellationIcon(nodes: busy), named: "constellation-reduce-motion")
			let sizes = HStack(alignment: .bottom, spacing: 8) {
				ForEach([16, 32, 64, 128], id: \.self) { side in
					ConstellationIcon(nodes: busy, time: 0.5).frame(width: CGFloat(side), height: CGFloat(side))
				}
			}
			try render(sizes, named: "constellation-sizes", side: nil)
		}

		private func render(_ view: some View, named name: String, side: CGFloat? = 256) throws {
			let renderer = ImageRenderer(content: view.frame(width: side, height: side).padding(8).background(Color.gray.opacity(0.25)))
			renderer.scale = 2
			let image = try #require(renderer.cgImage)
			let data = try #require(NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:]))
			let folder = URL(filePath: try #require(Self.outputDirectory))
			try data.write(to: folder.appending(path: "\(name).png"))
		}
	}
#endif
