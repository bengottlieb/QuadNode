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
	static let background = Color(red: 0x26 / 255, green: 0x21 / 255, blue: 0x5C / 255)
	/// The tile while any session is working: pale lavender, so the working colours are mid-tones.
	static let workingBackground = Color(red: 0xDC / 255, green: 0xD8 / 255, blue: 0xFA / 255)
	static let edge = Color(red: 0x53 / 255, green: 0x4A / 255, blue: 0xB7 / 255)
	static let idle = Color(red: 0xAF / 255, green: 0xA9 / 255, blue: 0xEC / 255)
	static let working = Color(red: 0x37 / 255, green: 0x8A / 255, blue: 0xDD / 255)
}

#Preview("States") {
	HStack {
		ConstellationIcon()
		ConstellationIcon(isWorking: true)
		ConstellationIcon(isWorking: true, time: 0.6)
	}
	.padding()
}
