import Testing
@testable import QuadUI

/// The remote composer's one button (docs/protocol.md §7): Take Over while a takeover applies, else Send (nil here);
/// ⌥ turns either into Move to this Mac… when the session can move; every one has a tooltip.
@MainActor struct RemotePrimaryActionTests {
	static let move = ComposerPrimaryAction(title: MoveSessionText.moveTitle, systemImage: "laptopcomputer.and.arrow.down", help: "Continue this session on this Mac.") {}

	static func remote(_ phase: RemoteTakeOverPhase?, move: ComposerPrimaryAction? = move, option: Bool = false, sendsDraft: Bool = false) -> ComposerPrimaryAction? {
		.remote(takeOver: phase, move: move, isOptionHeld: option, nodeName: "Studio", sendsDraft: sendsDraft) {}
	}

	@Test func takeOverWhileItApplies() throws {
		let available = try #require(Self.remote(.available))
		#expect(available.title == "Take Over" && available.isEnabled && available.showsTitle)
		#expect(available.help == "Run it in QuadNode on Studio. Hold ⌥ to move the session to this Mac instead.")
		#expect(Self.remote(.available, move: nil)?.help == "Run it in QuadNode on Studio.", "no hint when it can't move")
		#expect(Self.remote(.available, sendsDraft: true)?.help.hasPrefix("Run it in QuadNode on Studio and send your message.") == true)
		let blocked = try #require(Self.remote(.blocked("Busy in Terminal")))
		#expect(!blocked.isEnabled && blocked.help.hasPrefix("Busy in Terminal"))
		let inProgress = try #require(Self.remote(.inProgress))
		#expect(inProgress.title == "Taking Over…" && inProgress.isInProgress && !inProgress.isEnabled)
	}

	@Test func optionTurnsItIntoMove() {
		#expect(Self.remote(.available, option: true)?.title == "Move to this Mac…")
		#expect(Self.remote(nil, option: true)?.title == "Move to this Mac…", "Send's place, or the follow-only line's")
		#expect(Self.remote(.available, move: nil, option: true)?.title == "Take Over", "nothing to move: ⌥ changes nothing")
		#expect(Self.remote(nil) == nil, "Send, or no button on the follow-only line")
	}

	@Test func sendHasATooltip() {
		let send = ComposerPrimaryAction.send(isEnabled: true) {}
		#expect(send.title == "Send" && !send.showsTitle && send.help == "Send the message (⌘↩).")
		#expect(RemoteControlText.withMoveHint("Send the message (⌘↩).", isMovable: true) == "Send the message (⌘↩). Hold ⌥ to move the session to this Mac instead.")
	}
}
