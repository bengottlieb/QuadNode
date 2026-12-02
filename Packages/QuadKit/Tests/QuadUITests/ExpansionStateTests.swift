import Testing
@testable import QuadUI

@MainActor struct ExpansionStateTests {
	@Test func togglesPerIdAndKeepsOthers() {
		let state = ExpansionState()
		state.toggle("row-1")
		state.toggle("row-1#input")
		state.toggle("row-1#input")
		#expect(state.isExpanded("row-1"))
		#expect(!state.isExpanded("row-1#input"))
		#expect(!state.isExpanded("row-2"))
	}
}
