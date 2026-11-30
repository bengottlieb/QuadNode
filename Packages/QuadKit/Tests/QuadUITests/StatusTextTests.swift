import Foundation
import Testing
import QuadSessions
@testable import QuadUI

/// The compact sidebar label and board activity line for each demo phase.
struct StatusTextTests {
	private let now = Date(timeIntervalSince1970: 2_000_000_000)

	private func status(_ id: String) throws -> SessionProcessStatus {
		try #require(DemoFixtures.processStatuses(now: now)[id])
	}

	@Test func compactLabels() throws {
		#expect(StatusText.compact(try status("demo-live"), now: now) == "Working · Bash 0:42")
		#expect(StatusText.compact(try status("demo-flaky"), now: now) == "Idle")
		#expect(StatusText.compact(try status("demo-approve"), now: now) == "Needs you · permission")
		#expect(StatusText.compact(try status("demo-devserver"), now: now) == "Background")
		#expect(StatusText.compact(try status("demo-stalled"), now: now) == "Stalled")
		#expect(StatusText.compact(try status("demo-crashed"), now: now) == "Crashed")
		#expect(StatusText.compact(SessionProcessStatus(phase: .inactive), now: now) == nil)
	}

	@Test func subagentsAloneAreCounted() throws {
		var working = try status("demo-live")
		working.current = .tools([.init(id: "toolu_a", name: "Agent", summary: "Find call sites")])
		#expect(StatusText.compact(working, now: now) == "Working · 2 agents")
		#expect(StatusText.activity(working, now: now) == "2 agents running")
	}

	@Test func activityLines() throws {
		#expect(StatusText.activity(try status("demo-live"), now: now) == "Bash: Run the parser test suite")
		#expect(StatusText.activity(try status("demo-approve"), now: now) == "Permission prompt for Write: Package.swift in Desktop app")
		#expect(StatusText.activity(try status("demo-devserver"), now: now) == "Run the dev server")
		#expect(StatusText.activity(try status("demo-stalled"), now: now) == "Rate limited — retry 6 of 10")
		#expect(StatusText.activity(try status("demo-crashed"), now: now) == "The Desktop app process (pid 4247) is gone")
		#expect(StatusText.activity(try status("demo-flaky"), now: now) == "Remote Control linked")
	}

	@Test func elapsedTimes() {
		#expect(StatusText.elapsed(42) == "0:42")
		#expect(StatusText.elapsed(725) == "12:05")
		#expect(StatusText.elapsed(3723) == "1:02:03")
		#expect(StatusText.elapsed(-3) == "0:00")
	}
}
