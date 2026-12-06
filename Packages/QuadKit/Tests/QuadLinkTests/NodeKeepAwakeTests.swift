import Foundation
import Testing
@testable import QuadLink

/// The idle-sleep assertion is held only while sharing is on and the Mac is on AC power, and never twice.
@MainActor struct NodeKeepAwakeTests {
	let assertion = FakeSleepAssertion()

	@Test func followsSharingAndPowerSource() {
		let keepAwake = NodeKeepAwake(assertion: assertion)
		keepAwake.update(isSharing: true, source: .ac)
		#expect(keepAwake.isHeld && assertion.isHeld)
		keepAwake.update(isSharing: true, source: .battery)
		#expect(!keepAwake.isHeld && !assertion.isHeld)
		keepAwake.update(isSharing: true, source: .ac)
		#expect(keepAwake.isHeld && assertion.isHeld)
		keepAwake.update(isSharing: false, source: .ac)
		#expect(!keepAwake.isHeld && !assertion.isHeld)
		#expect(assertion.log == ["begin", "end", "begin", "end"])
	}

	@Test func neverHoldsTwiceOrReleasesWhatItDoesNotHold() {
		let keepAwake = NodeKeepAwake(assertion: assertion)
		keepAwake.update(isSharing: false, source: .ac)
		keepAwake.update(isSharing: true, source: .battery)
		#expect(assertion.log.isEmpty)
		keepAwake.update(isSharing: true, source: .ac)
		keepAwake.update(isSharing: true, source: .ac)
		#expect(assertion.log == ["begin"])
		keepAwake.update(isSharing: false, source: .battery)
		keepAwake.update(isSharing: false, source: .ac)
		#expect(assertion.log == ["begin", "end"])
	}
}
