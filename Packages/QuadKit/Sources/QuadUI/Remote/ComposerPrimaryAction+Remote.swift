import SwiftUI
import QuadModels

/// The one button of a remote session's composer or follow-only line (docs/protocol.md §7): "Take Over" while the
/// session can be taken over (sending the composer's message along when there is one, as Send would), else the
/// composer's Send; on macOS, holding ⌥ turns either into "Move to this Mac…" when its Mac says whether the session
/// can move (`move`, from `ComposerPrimaryAction.move`). Nil: the follow-only line has no button.
extension ComposerPrimaryAction {
	static func remote(takeOver phase: RemoteTakeOverPhase?, move: ComposerPrimaryAction?, isOptionHeld: Bool, nodeName: String, sendsDraft: Bool = false, takeOver: @escaping () -> Void) -> ComposerPrimaryAction? {
		if isOptionHeld, let move { return move }
		guard let phase else { return nil }
		let help = RemoteControlText.takeOverHelp(phase, nodeName: nodeName, sendsDraft: sendsDraft)
		return ComposerPrimaryAction(title: phase == .inProgress ? RemoteControlText.takingOverTitle : RemoteControlText.takeOverTitle, systemImage: "arrow.right.circle", isEnabled: phase == .available, isInProgress: phase == .inProgress, help: RemoteControlText.withMoveHint(help, isMovable: move != nil), action: takeOver)
	}
}
