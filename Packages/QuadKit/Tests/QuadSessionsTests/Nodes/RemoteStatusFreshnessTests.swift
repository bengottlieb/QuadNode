import Foundation
import QuadModels
import Testing
@testable import QuadSessions

/// A remote session's published status counts while its node is connected, or while it was heard from recently by
/// either path (and isn't asleep); past the limit it's inactive again.
struct RemoteStatusFreshnessTests {
	private let limit: TimeInterval = 1_500

	private func cloudNode(publishedAgo seconds: TimeInterval, asleep: Bool = false) -> RemoteNode {
		var node = RemoteSample.node(sessions: [RemoteSample.session("a", phase: .inFlight)], connected: false, receivedAt: Sample.now - seconds)
		node.source = .cloud
		if asleep { node.snapshot.power = NodePower(source: "battery", isKeptAwake: false, asleepSince: Sample.now - seconds) }
		return node
	}

	private func phase(_ node: RemoteNode, cloudFreshness: TimeInterval? = 1_500) throws -> SessionPhase {
		let remote = try #require(RemoteSession.summaries(from: [node], now: Sample.now, cloudFreshness: cloudFreshness).first?.remote)
		return SessionProcessStatus(remote: remote, isHidden: false).phase
	}

	@Test func connectedNodeShowsItsPublishedPhase() throws {
		let node = RemoteSample.node(sessions: [RemoteSample.session("a", phase: .inFlight)], connected: true, receivedAt: Sample.now - 3_600)
		#expect(try phase(node) == .inFlight)
		#expect(try phase(node, cloudFreshness: nil) == .inFlight)
	}

	@Test func freshCloudSnapshotShowsItsPublishedPhaseButIsNotConnected() throws {
		let node = cloudNode(publishedAgo: 600)
		#expect(try phase(node) == .inFlight)
		#expect(try phase(cloudNode(publishedAgo: limit)) == .inFlight)
		let remote = try #require(RemoteSession.summaries(from: [node], now: Sample.now, cloudFreshness: limit).first?.remote)
		#expect(remote.isStatusCurrent && !remote.isConnected)
	}

	@Test func staleCloudSnapshotIsInactive() throws {
		#expect(try phase(cloudNode(publishedAgo: limit + 1)) == .inactive)
		#expect(try phase(cloudNode(publishedAgo: 600), cloudFreshness: nil) == .inactive)
	}

	@Test func asleepNodeIsInactive() throws {
		#expect(try phase(cloudNode(publishedAgo: 60, asleep: true)) == .inactive)
	}

	@Test func aNearbySnapshotHeldAfterDisconnectingIsCurrentWhileHeardFromRecently() throws {
		let recent = RemoteSample.node(sessions: [RemoteSample.session("a", phase: .inFlight)], connected: false, receivedAt: Sample.now - 600)
		#expect(try phase(recent) == .inFlight)
		#expect(try phase(recent, cloudFreshness: nil) == .inactive)
		let old = RemoteSample.node(sessions: [RemoteSample.session("a", phase: .inFlight)], connected: false, receivedAt: Sample.now - limit - 1)
		#expect(try phase(old) == .inactive)
		var keptAlive = old
		keptAlive.lastHeardAt = Sample.now - 60
		#expect(try phase(keptAlive) == .inFlight)
		var asleep = keptAlive
		asleep.snapshot.power = NodePower(source: "battery", isKeptAwake: false, asleepSince: Sample.now - 30)
		#expect(try phase(asleep) == .inactive)
	}

	@Test func lastHeardAtIsNeverBeforeReceivedAt() {
		let node = RemoteSample.node(sessions: [], receivedAt: Sample.now)
		#expect(node.lastHeardAt == Sample.now)
		let snapshot = node.snapshot
		#expect(RemoteNode(snapshot: snapshot, receivedAt: Sample.now, source: .nearby, isConnected: false, lastHeardAt: Sample.now - 60).lastHeardAt == Sample.now)
		#expect(RemoteNode(snapshot: snapshot, receivedAt: Sample.now, source: .nearby, isConnected: false, lastHeardAt: Sample.now + 60).lastHeardAt == Sample.now + 60)
	}

	@Test func expiryIsWhenAFreshCloudSnapshotPassesTheLimit() {
		#expect(cloudNode(publishedAgo: 600).statusExpiry(cloudFreshness: limit, now: Sample.now) == Sample.now - 600 + limit)
		#expect(cloudNode(publishedAgo: limit + 1).statusExpiry(cloudFreshness: limit, now: Sample.now) == nil)
		#expect(cloudNode(publishedAgo: 600, asleep: true).statusExpiry(cloudFreshness: limit, now: Sample.now) == nil)
		#expect(RemoteSample.node(sessions: [], connected: true).statusExpiry(cloudFreshness: limit, now: Sample.now) == nil)
		var keptAlive = cloudNode(publishedAgo: limit + 1)
		keptAlive.lastHeardAt = Sample.now - 60
		#expect(keptAlive.statusExpiry(cloudFreshness: limit, now: Sample.now) == Sample.now - 60 + limit)
	}
}
