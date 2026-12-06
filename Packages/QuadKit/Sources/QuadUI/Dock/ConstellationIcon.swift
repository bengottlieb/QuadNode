import SwiftUI

/// The app icon's constellation, drawn live: the rounded-square tile on the macOS icon grid, four nodes joined by
/// edges. While working, the nodes pulse (out of step) and randomly trade palette colours (blue when static), every edge carries flowing indigo dashes
/// and the tile turns pale lavender (`ConstellationPalette.workingBackground`); the idle frame matches the app icon exactly.
/// Everything scales from the view's size. Used by the Dock tile and previews.
public struct ConstellationIcon: View {
	let isWorking: Bool
	/// Seconds into the animation; nil draws the static frame (also used for Reduce Motion).
	let time: TimeInterval?
	let seed: UInt64

	public init(isWorking: Bool = false, time: TimeInterval? = nil, seed: UInt64? = nil) {
		self.isWorking = isWorking
		self.time = time
		self.seed = seed ?? ConstellationNodeColors.launchSeed
	}

	public var body: some View {
		Canvas { context, size in
			ConstellationDrawing(isWorking: isWorking, time: time, side: min(size.width, size.height), seed: seed).draw(in: context)
		}
		.aspectRatio(1, contentMode: .fit)
		.accessibilityHidden(true)
	}
}

/// The icon's colours (also in `QuadNode/AppIcon.icon`).
enum ConstellationPalette {
	static let background = ConstellationNodeColors.RGB(0x26215C).color
	/// The tile while any session is working: pale lavender, so the working colours are mid-tones.
	static let workingBackground = ConstellationNodeColors.RGB(0xDCD8FA).color
	static let edge = ConstellationNodeColors.RGB(0x534AB7).color
	static let idle = ConstellationNodeColors.RGB(0xAFA9EC).color
	static let working = ConstellationNodeColors.RGB(0x378ADD).color
}

#Preview("States") {
	HStack {
		ConstellationIcon()
		ConstellationIcon(isWorking: true)
		ConstellationIcon(isWorking: true, time: 0.6)
	}
	.padding()
}
