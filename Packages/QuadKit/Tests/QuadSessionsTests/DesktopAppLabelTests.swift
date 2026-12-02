import Foundation
import Testing
@testable import QuadSessions

/// Short names for desktop app profiles, shown on session rows when there's more than one.
struct DesktopAppLabelTests {
	private let support = URL(filePath: "/tmp/quadnode-tests/Application Support", directoryHint: .isDirectory)
	private let cliId = "6c4a4406-6be8-4ec0-8345-f7c357fa5965"

	private func profile(_ relative: String) -> URL {
		support.appending(path: relative, directoryHint: .isDirectory)
	}

	private func record(_ relative: String, id: String = "local_a") -> DesktopAppLink.Session {
		.init(desktopId: id, profileDirectory: profile(relative))
	}

	@Test func standardProfileIsDesktop() {
		#expect(DesktopAppLink.label(profileDirectory: profile("Claude")) == "Main")
	}

	@Test func keeperInstanceIsItsCapitalisedName() {
		#expect(DesktopAppLink.label(profileDirectory: profile("claude-keeper/instances/tetricus")) == "Tetricus")
	}

	@Test func unknownFolderIsItsName() {
		#expect(DesktopAppLink.label(profileDirectory: profile("Claude-3p")) == "Claude-3p")
		#expect(DesktopAppLink.label(profileDirectory: URL(filePath: "/Users/someone/custom-profile")) == "custom-profile")
	}

	@Test func sessionInTwoProfilesHasBothLabels() {
		let index: DesktopAppLink.Index = [cliId: [record("Claude"), record("claude-keeper/instances/tetricus", id: "local_b")]]
		#expect(DesktopAppLink.labels(cliSessionId: cliId, index: index) == ["Main", "Tetricus"])
		#expect(DesktopAppLink.profileCount(index: index) == 2)
	}

	@Test func sessionWithoutRecordsHasNoLabels() {
		let index: DesktopAppLink.Index = ["other": [record("Claude")]]
		#expect(DesktopAppLink.labels(cliSessionId: cliId, index: index).isEmpty)
		#expect(DesktopAppLink.labels(cliSessionId: cliId, index: [:]).isEmpty)
	}

	@Test func singleProfileIndexCountsOnce() {
		let index: DesktopAppLink.Index = [cliId: [record("Claude"), record("Claude", id: "local_b")], "other": [record("Claude", id: "local_c")]]
		#expect(DesktopAppLink.profileCount(index: index) == 1)
		#expect(DesktopAppLink.labels(cliSessionId: cliId, index: index) == ["Main"])
		#expect(DesktopAppLink.profileCount(index: [:]) == 0)
	}
}
