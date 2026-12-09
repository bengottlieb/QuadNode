import Foundation
import Testing
@testable import QuadLink

/// Whole-system CPU use from two tick readings, and the live sampler on this Mac.
struct CPUTicksTests {
	@Test func percentFromTickDeltas() {
		let earlier = CPUTicks(busy: 1_000, idle: 9_000)
		#expect(CPUTicks(busy: 1_380, idle: 9_620).percent(since: earlier) == 38)
		#expect(CPUTicks(busy: 1_000, idle: 9_400).percent(since: earlier) == 0)
		#expect(CPUTicks(busy: 1_800, idle: 9_000).percent(since: earlier) == 100)
	}

	@Test func noTicksOrAWrappedCounterGiveNothing() {
		let earlier = CPUTicks(busy: 1_000, idle: 9_000)
		#expect(earlier.percent(since: earlier) == nil)
		#expect(CPUTicks(busy: 10, idle: 9_500).percent(since: earlier) == nil)
		#expect(CPUTicks(busy: 1_500, idle: 20).percent(since: earlier) == nil)
	}

	#if os(macOS)
		@Test func samplerPublishesFromTheSecondReading() async throws {
			var sampler = MacLoadSampler()
			#expect(sampler.sample() == nil)
			try await Task.sleep(for: .milliseconds(200))
			let sampled = sampler.sample()
			let load = try #require(sampled)
			#expect((0...100).contains(load.cpuPercent) && load.cpuPercent % 10 == 0)
			#expect(load.totalMemoryBytes > 0 && load.availableMemoryBytes <= load.totalMemoryBytes)
		}
	#endif
}
