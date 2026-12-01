import Testing
@testable import QuadUI

struct ConstellationNodeColorsTests {
	typealias Colors = ConstellationNodeColors

	@Test func deterministicForSeedAndSlot() {
		#expect(Colors.indices(slot: 12, seed: 5) == Colors.indices(slot: 12, seed: 5))
		#expect(Colors.colors(at: 9.3, seed: 5) == Colors.colors(at: 9.3, seed: 5))
		#expect((0 ..< 20).map { Colors.indices(slot: $0, seed: 5) } != (0 ..< 20).map { Colors.indices(slot: $0, seed: 6) })
	}

	@Test func exactlyOneNodeChangesPerSlot() {
		for slot in 1 ..< 200 {
			let before = Colors.indices(slot: slot - 1, seed: 42)
			let after = Colors.indices(slot: slot, seed: 42)
			#expect(zip(before, after).filter { $0 != $1 }.count == 1)
		}
	}

	@Test func nodesChangeOverTimeStayInPaletteAndNeverMatch() {
		for seed in UInt64(0) ..< 5 {
			let history = (0 ..< 300).map { Colors.indices(slot: $0, seed: seed) }
			for state in history {
				#expect(state.allSatisfy { Colors.palette.indices.contains($0) })
				#expect(Set(state).count > 1)
			}
			for node in 0 ..< Colors.nodeCount { #expect(Set(history.map { $0[node] }).count > 1) }
		}
	}

	@Test func crossfadeSettlesAfterFadeLength() {
		let settled = Colors.colors(at: 3 * Colors.slotLength + Colors.fadeLength, seed: 1)
		#expect(settled == Colors.colors(at: 3 * Colors.slotLength + Colors.slotLength - 0.01, seed: 1))
	}
}
