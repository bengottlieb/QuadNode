import Foundation
@testable import QuadLink

/// The fake's side of retiring this node's previous id: records each request, and throws while `failsToRetire` is set.
extension FakeCloud {
	var retired: [String] { state.withLock { $0.retired } }
	var failsToRetire: Bool {
		get { state.withLock { $0.failsToRetire } }
		set { state.withLock { $0.failsToRetire = newValue } }
	}

	func retire(nodeID: String) async throws {
		let fails = state.withLock { state in
			state.retired.append(nodeID)
			return state.failsToRetire
		}
		if fails { throw NodeLinkUnavailable("iCloud couldn't be reached.") }
	}
}
