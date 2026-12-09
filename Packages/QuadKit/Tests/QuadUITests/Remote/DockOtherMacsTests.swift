import Foundation
import QuadModels
import QuadSessions
import Testing
@testable import QuadUI

/// Other Macs' working sessions animate the Dock tile by default (`DockShowsAllMacsSetting`), never badge it, and don't
/// count at all with the setting off.
@MainActor struct DockOtherMacsTests {
	typealias F = RemoteFixtures

	@Test func defaultIsAllMacs() {
		#expect(DockShowsAllMacsSetting.defaultValue)
	}

	@Test func aWorkingRemoteSessionAnimatesByDefault() {
		let workspace = F.workspace(local: [F.local("here")], nodes: [F.node(sessions: [F.session("work", phase: .inFlight)])])
		#expect(workspace.dockConstellation == DockConstellation(isWorking: true, badge: nil))
		#expect(workspace.dockConstellation(includingOtherMacs: true).isWorking)
	}

	@Test func thisMacOnlyIgnoresAWorkingRemoteSession() {
		let workspace = F.workspace(local: [F.local("here")], nodes: [F.node(sessions: [F.session("work", phase: .inFlight)])])
		#expect(workspace.dockConstellation(includingOtherMacs: false) == .idle)
	}

	@Test func aRemoteSessionNeedingYouNeverBadges() {
		let sessions = [F.session("wait", phase: .waitingForYou), F.session("work", phase: .inFlight)]
		let workspace = F.workspace(local: [F.local("here")], nodes: [F.node(sessions: sessions)])
		#expect(workspace.dockConstellation(includingOtherMacs: true) == DockConstellation(isWorking: true, badge: nil))
		#expect(workspace.dockConstellation(includingOtherMacs: false) == .idle)
	}

	@Test func aDisconnectedMacsSessionsNeverCount() {
		let node = F.node(sessions: [F.session("work", phase: .inFlight)], connected: false, receivedAt: .now - 3600)
		let workspace = F.workspace(local: [F.local("here")], nodes: [node])
		#expect(workspace.dockConstellation(includingOtherMacs: true) == .idle)
	}
}
