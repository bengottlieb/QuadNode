import Foundation
import QuadModels
@testable import QuadLink

/// `LinkedNodes` through a shared in-memory iCloud: the follower sees the owner's fresh iCloud snapshot, so with no
/// Nearby connection its route to the owner is iCloud.
extension LinkedNodes {
	static func cloudSettings() -> FollowSettings {
		var settings = FollowSettings()
		settings.heartbeat = .seconds(60)
		settings.lifetime = 30
		settings.poll = .milliseconds(20)
		settings.cloudHeartbeat = .seconds(60)
		settings.cloudLifetime = 30
		settings.cloudPoll = .milliseconds(30)
		settings.cloudSendInterval = .milliseconds(20)
		settings.cloudActivePoll = .milliseconds(40)
		settings.cloudRequestPoll = .milliseconds(40)
		settings.cloudTransferPoll = .seconds(60)
		settings.cloudCommandTimeout = .seconds(5)
		return settings
	}

	/// Starts both links (Nearby on, nothing connected) and waits until the follower reaches the owner through iCloud.
	func connectThroughCloud() async throws {
		owner.start()
		follower.start()
		guard await LinkSample.eventually({ self.owner.cloudState == .on && self.follower.cloudState == .on }) else { throw LinkTimeout() }
		owner.publish(LinkSample.snapshot(node: "owner", sessions: ["s1"]))
		showOwnerInCloud()
		guard await LinkSample.eventually({ self.follower.route(to: "owner").isCloud }) else { throw LinkTimeout() }
	}

	/// The follower fetches the owner's snapshot record, published just now.
	func showOwnerInCloud(power: NodePower? = nil) {
		var snapshot = LinkSample.snapshot(node: "owner", sessions: ["s1"], at: Date.now.timeIntervalSince(LinkSample.start))
		snapshot.power = power
		followerCloud?.emit(.received([NodeCloudRecord(nodeID: "owner", updatedAt: .now, snapshot: try! snapshot.encoded())]))
	}

	/// The node-to-node records in the hub from `sender`.
	func records(from sender: String, _ kind: NodeCloudMessage.Kind? = nil) -> [NodeCloudMessage] {
		(ownerCloud?.hub?.records ?? []).filter { $0.senderNodeID == sender && (kind == nil || $0.kind == kind) }
	}

	var followed: FollowedTranscript? { follower.followedTranscripts[Self.key] }
}
