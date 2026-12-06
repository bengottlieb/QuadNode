import Foundation
import Nearby
import QuadModels
@testable import QuadLink

/// Control through `LinkedNodes`: the owner hosting `s1`, the follower following it live, commands delivered straight
/// to the owner, and what the owner sent back.
extension LinkedNodes {
	static func controlSettings(commandTimeout: Duration = .seconds(5)) -> FollowSettings {
		var settings = FollowSettings()
		settings.heartbeat = .seconds(60)
		settings.lifetime = 30
		settings.poll = .milliseconds(20)
		settings.commandTimeout = commandTimeout
		return settings
	}

	/// The owner hosts `session` as `s1` (and nothing else), with control allowed or not.
	func host(_ session: FakeControlledSession?, allowing: Bool = true) {
		owner.controllableSession = { id in id == "s1" ? session : nil }
		owner.allowsRemoteControl = allowing
	}

	/// Connects, and has the follower follow `s1` until the owner serves it and the follower is live.
	func followLive() async throws {
		try write(0..<1)
		try await connect()
		follower.startFollowing(Self.key)
		guard await LinkSample.eventually({ self.follower.followedTranscripts[Self.key]?.status == .live && !self.owner.servedFollows.isEmpty }) else { throw LinkTimeout() }
	}

	func command(_ kind: SessionCommand.Kind, id: UUID = UUID(), sentAt: Date = .now) -> SessionCommand {
		SessionCommand(id: id, senderNodeID: "follower", ownerNodeID: "owner", sessionID: "s1", sentAt: sentAt, kind: kind)
	}

	/// Hands `command` to the owner as if the follower had sent it.
	func deliver(_ command: SessionCommand) throws {
		ownerTransport.emit(.messageReceived(SessionCommandMessage(command: try command.encoded()), from: LinkSample.peer("follower-peer")))
	}

	/// Delivers `command` and waits for the owner's answer to it.
	func outcome(of command: SessionCommand) async throws -> SessionCommandResult.Outcome? {
		let before = results.count
		try deliver(command)
		_ = await LinkSample.eventually { self.results.count > before }
		return results.last { $0.commandID == command.id }?.outcome
	}

	var results: [SessionCommandResult] {
		ownerTransport.messages.compactMap { ($0 as? SessionCommandResultMessage).flatMap { try? SessionCommandResult.decode($0.result) } }
	}

	var liveStatesSent: [SessionLiveState] {
		ownerTransport.messages.compactMap { ($0 as? SessionLiveStateMessage).flatMap { try? SessionLiveState.decode($0.state) } }
	}
}
