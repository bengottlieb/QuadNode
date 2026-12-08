import Foundation
import QuadModels

/// The iCloud side's schedule for node-to-node records (docs/protocol.md §8), which doesn't rely on pushes (CloudKit
/// never pushes between two instances on one Mac, and a push can be missed): the requests zone is fetched every
/// `cloudRequestPoll`, or every `cloudActivePoll` while this node follows, serves, awaits an answer or takes part in a
/// move through iCloud; a follower with a follow open through iCloud also fetches the transfer zone every
/// `cloudTransferPoll`, and a node receiving a move's bytes through iCloud every round. Each round also sweeps this
/// node's expired records and moves follows between routes as nodes come and go.
extension NodeLink {
	func startCloudLoop() {
		guard let cloud, cloudLink.loop == nil else { return }
		let tick = followSettings.cloudActivePoll
		cloudLink.lastRequestFetch = .now
		cloudLink.loop = Task { [weak self] in
			while !Task.isCancelled {
				do { try await Task.sleep(for: tick) } catch { return }
				guard let self else { return }
				await cloudRound(cloud)
			}
		}
	}

	/// Whether this node is in the middle of something through iCloud, so answers are worth fetching often.
	var isCloudActive: Bool {
		hasCloudFollow || servedFollows.values.contains(where: \.isCloud) || sentCommands.values.contains { $0.status == .sending } || hasCloudMove
	}

	private func cloudRound(_ cloud: any NodeCloudTransport) async {
		let now = ContinuousClock.now
		let interval = isCloudActive ? followSettings.cloudActivePoll : followSettings.cloudRequestPoll
		if cloudLink.lastRequestFetch.map({ now - $0 >= interval }) ?? true {
			cloudLink.lastRequestFetch = now
			await cloud.fetchRequests()
		}
		if hasIncomingCloudMove || (hasCloudFollow && cloudLink.lastTransferFetch.map({ ContinuousClock.now - $0 >= followSettings.cloudTransferPoll }) ?? true) {
			fetchTransfersIfNeeded()
		}
		sweepOwnCloudRecords()
		sweepMoveRecords()
		updateFollowRoutes()
	}
}
