import Foundation
import QuadModels
import Synchronization
import Testing
@testable import QuadLink

/// Retiring this node's previous id: its record is deleted from iCloud once the iCloud side starts, remembered only
/// once that worked, and its snapshot is never listed as another Mac's.
@MainActor struct NodeLinkRetirementTests {
	/// What `node.json` holds in the app: the previous id until `forget` runs.
	final class PreviousID: Sendable {
		let value: Mutex<String?>
		let forgetCount = Mutex(0)

		init(_ value: String?) { self.value = Mutex(value) }

		var count: Int { forgetCount.withLock { $0 } }

		func forget() {
			value.withLock { $0 = nil }
			forgetCount.withLock { $0 += 1 }
		}
	}

	let transports = FakeTransports()

	private func link(_ previous: PreviousID, cloud: FakeCloud) -> NodeLink {
		NodeLink(nodeInfo: { LinkSample.local }, keys: FixedNodeLinkKey(LinkSample.key), makeTransport: transports.make, cloud: cloud, cloudSettleDelay: .seconds(60), previousNodeID: { previous.value.withLock { $0 } }, forgetPreviousNodeID: previous.forget)
	}

	private func started(_ link: NodeLink) async {
		link.start()
		#expect(await LinkSample.eventually { link.cloudState == .on })
	}

	@Test func deletesThePreviousRecordOnce() async {
		let cloud = FakeCloud()
		let previous = PreviousID("old-local")
		let link = link(previous, cloud: cloud)
		await started(link)
		#expect(await LinkSample.eventually { previous.count == 1 })
		#expect(cloud.retired == ["old-local"])
		await link.restart()
		#expect(await LinkSample.eventually { link.cloudState == .on })
		try? await Task.sleep(for: .milliseconds(50))
		#expect(cloud.retired == ["old-local"] && previous.count == 1)
		await link.stop()
	}

	@Test func aFailedDeleteIsRetriedNextLaunch() async {
		let cloud = FakeCloud()
		cloud.failsToRetire = true
		let previous = PreviousID("old-local")
		let first = link(previous, cloud: cloud)
		await started(first)
		#expect(await LinkSample.eventually { cloud.retired == ["old-local"] })
		try? await Task.sleep(for: .milliseconds(50))
		#expect(previous.count == 0)
		await first.stop()

		cloud.failsToRetire = false
		let next = link(previous, cloud: cloud)
		await started(next)
		#expect(await LinkSample.eventually { previous.count == 1 })
		#expect(cloud.retired == ["old-local", "old-local"])
		await next.stop()
	}

	@Test func deletesNothingWithoutADifferentPreviousID() async {
		for value in [nil, LinkSample.local.id] {
			let cloud = FakeCloud()
			let previous = PreviousID(value)
			let link = link(previous, cloud: cloud)
			await started(link)
			try? await Task.sleep(for: .milliseconds(50))
			#expect(cloud.retired.isEmpty && previous.count == 0)
			await link.stop()
		}
	}

	@Test func neverListsThePreviousNode() async throws {
		let cloud = FakeCloud()
		cloud.failsToRetire = true
		let link = link(PreviousID("old-local"), cloud: cloud)
		await started(link)
		cloud.emit(.received([try FakeCloud.record(LinkSample.snapshot(node: "old-local")), try FakeCloud.record(LinkSample.snapshot(node: "laptop"))]))
		#expect(await LinkSample.eventually { link.remoteNodes["laptop"] != nil })
		#expect(link.remoteNodes["old-local"] == nil)
		await link.stop()
	}
}
