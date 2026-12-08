import Foundation
import QuadModels
import Testing
@testable import QuadSessions

/// `git status --porcelain=v2 --branch` parsing.
struct GitStatusTests {
	static let header = "# branch.oid 1a2b3c\n# branch.head main\n# branch.upstream origin/main\n"

	@Test func cleanAndInSync() throws {
		let status = try #require(GitStatus(porcelain: Self.header + "# branch.ab +0 -0\n"))
		#expect(status.commit == "1a2b3c" && status.branch == "main" && status.upstream == "origin/main")
		#expect(!status.needsUnpublishedCount)
		#expect(status.pendingChanges() == PendingChanges())
		#expect(!status.pendingChanges().isPending)
	}

	@Test func everyEntryKindIsUncommitted() throws {
		let entries = [
			"1 .M N... 100644 100644 100644 aaa bbb Sources/App.swift",
			"1 A. N... 000000 100644 100644 000 bbb New File.swift",
			"2 R. N... 100644 100644 100644 aaa bbb R100 New.swift\tOld.swift",
			"u UU N... 100644 100644 100644 100644 aaa bbb ccc Conflict.swift",
			"? untracked.txt",
		]
		for entry in entries {
			let status = try #require(GitStatus(porcelain: Self.header + "# branch.ab +0 -0\n" + entry + "\n"))
			#expect(status.hasUncommitted, "\(entry)")
		}
		let ignored = try #require(GitStatus(porcelain: Self.header + "! build/\n"))
		#expect(!ignored.hasUncommitted)
		let all = try #require(GitStatus(porcelain: Self.header + entries.joined(separator: "\n") + "\n! build/\n"))
		#expect(all.changeCount == entries.count)
	}

	@Test func aheadAndBehind() throws {
		let status = try #require(GitStatus(porcelain: Self.header + "# branch.ab +3 -2\n? x\n"))
		#expect(status.ahead == 3 && status.behind == 2)
		#expect(status.pendingChanges() == PendingChanges(hasUncommitted: true, unpushedCount: 3))
		let behindOnly = try #require(GitStatus(porcelain: Self.header + "# branch.ab +0 -5\n"))
		#expect(!behindOnly.pendingChanges().isPending)
	}

	@Test func noUpstreamUsesTheUnpublishedCount() throws {
		let status = try #require(GitStatus(porcelain: "# branch.oid 1a2b3c\n# branch.head feature\n"))
		#expect(status.upstream == nil && status.needsUnpublishedCount)
		#expect(status.pendingChanges(unpublished: 4).unpushedCount == 4)
		#expect(status.pendingChanges().unpushedCount == 0)
	}

	@Test func initialRepositoryNeedsNoCount() throws {
		let status = try #require(GitStatus(porcelain: "# branch.oid (initial)\n# branch.head main\n? README.md\n"))
		#expect(status.commit == nil && !status.needsUnpublishedCount && status.hasUncommitted)
	}

	@Test func detachedHead() throws {
		let status = try #require(GitStatus(porcelain: "# branch.oid 1a2b3c\n# branch.head (detached)\n"))
		#expect(status.branch == nil && status.upstream == nil && status.needsUnpublishedCount)
	}

	@Test func garbageIsUnknown() {
		#expect(GitStatus(porcelain: "") == nil)
		#expect(GitStatus(porcelain: "fatal: not a git repository\n") == nil)
		#expect(GitStatus(porcelain: "? stray\n1 nonsense\n# branch.head main\n") == nil)
		#expect(GitStatus(porcelain: "\u{0}\u{1}binary") == nil)
	}

	@Test func ignoresMalformedHeaderValues() throws {
		let status = try #require(GitStatus(porcelain: Self.header + "# branch.ab nonsense\n# stash 2\n"))
		#expect(status.ahead == 0 && status.behind == 0 && !status.hasUncommitted)
	}

	@Test func mergesWorkingCopies() {
		#expect(PendingChanges.merged([nil, nil]) == nil)
		#expect(PendingChanges.merged([PendingChanges(), nil]) == PendingChanges())
		let merged = PendingChanges.merged([PendingChanges(hasUncommitted: true), PendingChanges(unpushedCount: 2), PendingChanges(unpushedCount: 1)])
		#expect(merged == PendingChanges(hasUncommitted: true, unpushedCount: 3))
	}
}
