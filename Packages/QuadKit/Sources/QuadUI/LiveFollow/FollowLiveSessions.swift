import SwiftUI
import SharedSettings

/// "Follow Live Sessions": off by default; kept per device.
struct FollowsLiveSessionsSetting: SettingsKey {
	static let defaultValue = false
}

/// The toolbar toggle for Follow Live Sessions.
public struct FollowLiveToggle: View {
	@Setting(FollowsLiveSessionsSetting.self) private var isOn

	public init() {}

	public var body: some View {
		Toggle("Follow Live Sessions", systemImage: "dot.radiowaves.left.and.right", isOn: $isOn)
			.help("Always show a live session when there is one")
	}
}

extension View {
	/// Shows the live session while Follow Live Sessions is on and `isAvailable` (the window shows the list and the
	/// session side by side).
	public func followsLiveSessions(_ workspace: Workspace, isAvailable: Bool) -> some View {
		modifier(LiveSessionFollowing(workspace: workspace, isAvailable: isAvailable))
	}
}

private struct LiveSessionFollowing: ViewModifier {
	let workspace: Workspace
	let isAvailable: Bool
	@Setting(FollowsLiveSessionsSetting.self) private var isOn

	func body(content: Content) -> some View {
		content.task(id: isOn && isAvailable) {
			guard isOn, isAvailable else { return }
			await workspace.followLiveSessions()
		}
	}
}
