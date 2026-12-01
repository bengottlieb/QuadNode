import Foundation
import QuadModels
import QuadSessions

#if DEBUG
	/// `-demo` sessions spread over two repos (one session in a worktree), a plain folder and scratch, with
	/// branches, costs, tags, every board status (running: live busy and background work; needs you: the demo hosted session and
	/// a permission prompt in another app; paused: live idle, stalled, crashed and stored; done) and every process phase
	/// (`DemoFixtures.processStatuses`).
	extension DemoFixtures {
		static let renameSessionId = "11111111-2222-4333-8444-555555555555"
		static let demoRepo = "/Users/me/Projects/Demo"
		static let websiteRepo = "/Users/me/Projects/Website"

		static func sessions(now: Date) -> [SessionSummary] {
			func session(_ id: String, _ cwd: String, _ title: String, ago minutes: Double, branch: String?, cost: Double?, owner: String? = nil) -> SessionSummary {
				SessionSummary(id: id, fileURL: URL(filePath: "/dev/null"), cwd: cwd, title: title, lastPrompt: title, modified: now.addingTimeInterval(-minutes * 60), owner: owner.flatMap { liveRecord(id, cwd: cwd, status: $0) }, gitBranch: branch, costUSD: cost)
			}
			return [
				session("demo-live", demoRepo, "Add unit tests for the parser", ago: 1, branch: "feature/parser-tests", cost: 0.42, owner: "busy"),
				session(renameSessionId, demoRepo, "Rename foo", ago: 60, branch: "main", cost: 1.85),
				session("demo-flaky", demoRepo, "Investigate flaky CI job", ago: 180, branch: "main", cost: 0.66, owner: "idle"),
				session("demo-approve", demoRepo, "Bump the package dependencies", ago: 4, branch: "deps", cost: 0.18, owner: "waiting"),
				session("demo-devserver", websiteRepo, "Run the site locally and check the nav", ago: 2, branch: "main", cost: 0.27, owner: "shell"),
				session("demo-stalled", websiteRepo, "Migrate the image pipeline", ago: 22, branch: "images", cost: 1.4, owner: "busy"),
				session("demo-crashed", demoRepo, "Profile the slow launch", ago: 90, branch: "main", cost: 0.52),
				session("demo-worktree", demoRepo + "/.claude/worktrees/footer-fix", "Fix footer spacing", ago: 300, branch: "worktree-footer-fix", cost: 0.31),
				session("demo-scratch", "/private/tmp/quadnode-probe", "Probe the permission flow", ago: 120, branch: nil, cost: 0.01),
				session("demo-unguarded", websiteRepo, "Tidy up the CSS variables", ago: 120, branch: "main", cost: 0.09, owner: "idle"),
			session("demo-web", websiteRepo, "Fix the broken footer links", ago: 1_440, branch: "main", cost: 0.12),
				session("demo-redesign", websiteRepo, "Redesign the landing hero", ago: 2_880, branch: "redesign", cost: 3.2),
				session("demo-notes", "/Users/me/Notes", "Summarize meeting notes", ago: 7_200, branch: nil, cost: 0.05),
				session("demo-scaffold", websiteRepo, "Initial site scaffold", ago: 28_800, branch: "main", cost: 0.9),
			]
		}

		static func metadata(now: Date) -> [String: SessionMetadata] {
			[
				renameSessionId: SessionMetadata(tags: ["refactor"], isPinned: true),
				"demo-live": SessionMetadata(tags: ["tests"]),
				"demo-worktree": SessionMetadata(tags: ["ui", "bug"]),
				"demo-web": SessionMetadata(tags: ["ui", "bug"], isPinned: true),
				"demo-redesign": SessionMetadata(tags: ["ui"]),
				"demo-notes": SessionMetadata(isDone: true, doneAt: now.addingTimeInterval(-2 * 86_400)),
				"demo-scaffold": SessionMetadata(isDone: true, doneAt: now.addingTimeInterval(-19 * 86_400)),
			]
		}

		/// The demo paths don't exist on disk, so the resolver is told which ones are repositories.
		static var projects: RepoResolver {
			RepoResolver(known: [
				demoRepo: .repo(demoRepo),
				demoRepo + "/.claude/worktrees/footer-fix": .repo(demoRepo),
				websiteRepo: .repo(websiteRepo),
			])
		}

		private static func liveRecord(_ id: String, cwd: String, status: String) -> LiveSessionRecord? {
			try? JSONLines.decode(LiveSessionRecord.self, from: #"{"pid":4242,"sessionId":"\#(id)","cwd":"\#(cwd)","status":"\#(status)","entrypoint":"cli"}"#)
		}
	}
#endif
