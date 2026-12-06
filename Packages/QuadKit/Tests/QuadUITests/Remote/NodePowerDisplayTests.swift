import Foundation
import QuadModels
import QuadSessions
import Testing
@testable import QuadUI

/// Another Mac's power, as one short line, and carried from its snapshot to its listed sessions.
struct NodePowerDisplayTests {
	let now = Date(timeIntervalSince1970: 1_800_000_000)

	@Test func statusText() {
		#expect(NodePower(source: "ac", isKeptAwake: true).statusText(now: now) == nil)
		#expect(NodePower(source: "solar", isKeptAwake: false).statusText(now: now) == nil)
		#expect(NodePower(source: "battery", isKeptAwake: false).statusText(now: now) == "On battery")
		let earlier = now - 600
		let time = earlier.formatted(date: .omitted, time: .shortened)
		#expect(NodePower(source: "ac", isKeptAwake: true, asleepSince: earlier).statusText(now: now) == "Asleep since \(time)")
		#expect(NodePower(source: "battery", isKeptAwake: false, asleepSince: earlier).statusText(now: now) == "Asleep since \(time), on battery")
		let lastWeek = now - 7 * 86_400
		#expect(NodePower(source: "ac", isKeptAwake: true, asleepSince: lastWeek).statusText(now: now) == "Asleep since \(lastWeek.formatted(date: .abbreviated, time: .shortened))")
	}

	@Test func listedRemoteSessionsCarryTheNodesPower() {
		let power = NodePower(source: "battery", isKeptAwake: false, asleepSince: now - 60)
		let session = NodeSession(id: "s1", rawID: "s1", provider: "claude", modified: now, project: "scratch", phase: "idle")
		let snapshot = NodeSnapshot(node: NodeInfo(id: "studio", name: "Studio", appVersion: "1.0"), generatedAt: now, projects: [], sessions: [session], power: power)
		let summaries = RemoteSession.summaries(from: [RemoteNode(snapshot: snapshot, receivedAt: now, source: .cloud, isConnected: false)], now: now)
		#expect(summaries.map { $0.remote?.power } == [power])
	}
}
