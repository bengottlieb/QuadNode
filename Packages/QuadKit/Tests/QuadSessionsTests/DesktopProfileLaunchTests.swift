#if os(macOS)
	import Foundation
	import Testing
	@testable import QuadSessions

	struct DesktopProfileLaunchTests {
		private let support = URL(filePath: "/tmp/quadnode-tests/Application Support", directoryHint: .isDirectory)

		private func launch(_ relative: String) -> DesktopProfileLaunch {
			DesktopProfileLaunch(profile: support.appending(path: relative, directoryHint: .isDirectory), applicationSupport: support)
		}

		@Test func standardProfileLaunchesTheStockAppPlainly() {
			#expect(launch("Claude") == .standard)
			#expect(DesktopProfileLaunch.standard.bundleIdentifier == "com.anthropic.claudefordesktop")
		}

		@Test func keeperInstanceLaunchesItsWrapperApp() {
			#expect(launch("claude-keeper/instances/tetricus") == .keeper(instance: "tetricus"))
			#expect(launch("claude-keeper/instances/tetricus").bundleIdentifier == "dev.nevyn.ClaudeKeeper.instance.tetricus")
		}

		@Test func otherDirectoriesAreNotLaunchable() {
			#expect(launch("claude-keeper/instances/tetricus/nested") == .unsupported)
			#expect(launch("claude-keeper/instances") == .unsupported)
			#expect(launch("Claude-3p") == .unsupported)
			#expect(DesktopProfileLaunch(profile: URL(filePath: "/Users/someone/custom-profile"), applicationSupport: support) == .unsupported)
			#expect(DesktopProfileLaunch.unsupported.bundleIdentifier == nil)
		}

		@Test func equivalentSpellingsOfAPathMatch() {
			#expect(launch("claude-keeper/./instances/tetricus/") == .keeper(instance: "tetricus"))
			#expect(launch("Other/../Claude") == .standard)
		}
	}
#endif
