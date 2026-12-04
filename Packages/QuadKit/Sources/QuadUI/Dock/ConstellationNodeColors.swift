import SwiftUI

/// The node colours while working. Every `slotLength` seconds one node (chosen by a hash of seed and slot) switches
/// to another palette colour, fading over `fadeLength`. A pure function of (time, seed): the state at a slot is
/// replayed from slot 0, so no mutable state lives in the draw path.
enum ConstellationNodeColors {
	struct RGB: Equatable, Sendable {
		let red, green, blue: Double
		init(_ hex: UInt32) {
			red = Double((hex >> 16) & 0xFF) / 255
			green = Double((hex >> 8) & 0xFF) / 255
			blue = Double(hex & 0xFF) / 255
		}

		init(red: Double, green: Double, blue: Double) {
			self.red = red
			self.green = green
			self.blue = blue
		}

		var color: Color { Color(red: red, green: green, blue: blue) }

		func mixed(with other: RGB, _ amount: Double) -> RGB {
			RGB(red: red + (other.red - red) * amount, green: green + (other.green - green) * amount, blue: blue + (other.blue - blue) * amount)
		}
	}

	/// Mid-tones for the pale working tile: blue first (the static / Reduce Motion colour, `ConstellationPalette.working`), then purple, teal, pink, amber.
	static let palette: [RGB] = [RGB(0x378ADD), RGB(0x7F77DD), RGB(0x1D9E75), RGB(0xD4537E), RGB(0xEF9F27)]
	static let slotLength: TimeInterval = 0.75
	static let fadeLength: TimeInterval = 0.25
	static let nodeCount = 4
	/// Fixed for the lifetime of the app.
	static let launchSeed = UInt64.random(in: .min ... .max)

	/// Palette indices of the four nodes once slot `slot` has begun.
	static func indices(slot: Int, seed: UInt64) -> [Int] { replay(to: slot, seed: seed).now }

	/// The displayed colour of each node at `time` (seconds into the animation).
	static func colors(at time: TimeInterval, seed: UInt64) -> [Color] {
		let slot = max(0, Int((time / slotLength).rounded(.down)))
		let state = replay(to: slot, seed: seed)
		let fade = min(1, max(0, (time - Double(slot) * slotLength) / fadeLength))
		return (0 ..< nodeCount).map { palette[state.before[$0]].mixed(with: palette[state.now[$0]], fade).color }
	}

	private static func replay(to slot: Int, seed: UInt64) -> (before: [Int], now: [Int]) {
		var now = (0 ..< nodeCount).map { Int(hash(seed, 0, $0) % UInt64(palette.count)) }
		if Set(now).count == 1 { now[0] = (now[0] + 1) % palette.count }
		var before = now
		guard slot > 0 else { return (before, now) }
		for step in 1 ... slot {
			before = now
			let node = Int(hash(seed, step, 99) % UInt64(nodeCount))
			let others = Set(now.enumerated().filter { $0.offset != node }.map(\.element))
			let options = palette.indices.filter { $0 != now[node] && !(others.count == 1 && others.contains($0)) }
			now[node] = options[Int(hash(seed, step, 100) % UInt64(options.count))]
		}
		return (before, now)
	}

	/// SplitMix64 over the three inputs.
	private static func hash(_ seed: UInt64, _ slot: Int, _ salt: Int) -> UInt64 {
		var value = seed &+ UInt64(truncatingIfNeeded: slot) &* 0x9E37_79B9_7F4A_7C15 &+ UInt64(truncatingIfNeeded: salt) &* 0xD1B5_4A32_D192_ED03
		value = (value ^ (value >> 30)) &* 0xBF58_476D_1CE4_E5B9
		value = (value ^ (value >> 27)) &* 0x94D0_49BB_1331_11EB
		return value ^ (value >> 31)
	}
}
