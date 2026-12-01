import SwiftUI

/// The app icon's constellation, drawn live: the rounded-square tile on the macOS icon grid, four nodes joined by
/// edges. A working node is light blue and pulses, and edges touching one carry flowing dashes; a node waiting for
/// the user is orange. Everything scales from the view's size. Used by the Dock tile and previews.
public struct ConstellationIcon: View {
	let nodes: [ConstellationNode]
	/// Seconds into the animation; nil draws the static frame (also used for Reduce Motion).
	let time: TimeInterval?

	public init(nodes: [ConstellationNode] = DockConstellation.idle.nodes, time: TimeInterval? = nil) {
		self.nodes = nodes
		self.time = time
	}

	public var body: some View {
		Canvas { context, size in
			ConstellationDrawing(nodes: nodes, time: time, side: min(size.width, size.height)).draw(in: context)
		}
		.aspectRatio(1, contentMode: .fit)
		.accessibilityHidden(true)
	}
}

/// The icon's colours (also in `QuadNode/AppIcon.icon`).
enum ConstellationPalette {
	static let background = Color(red: 0x26 / 255, green: 0x21 / 255, blue: 0x5C / 255)
	static let edge = Color(red: 0x53 / 255, green: 0x4A / 255, blue: 0xB7 / 255)
	static let idle = Color(red: 0xAF / 255, green: 0xA9 / 255, blue: 0xEC / 255)
	static let working = Color(red: 0x85 / 255, green: 0xB7 / 255, blue: 0xEB / 255)
	static let needsYou = Color(red: 0xEF / 255, green: 0x9F / 255, blue: 0x27 / 255)

	static func fill(_ node: ConstellationNode) -> Color {
		switch node {
		case .idle: idle
		case .working: working
		case .needsYou: needsYou
		}
	}
}

#Preview("States") {
	HStack {
		ConstellationIcon()
		ConstellationIcon(nodes: [.needsYou, .working, .working, .idle])
		ConstellationIcon(nodes: [.needsYou, .working, .working, .idle], time: 0.6)
	}
	.padding()
}
