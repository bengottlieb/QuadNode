import Foundation
import Testing
import QuadModels
@testable import QuadSessions

struct SmartCollectionTests {
	var calendar: Calendar {
		var calendar = Calendar(identifier: .gregorian)
		calendar.timeZone = TimeZone(identifier: "UTC")!
		return calendar
	}

	func matches(_ collection: SmartCollection, _ session: SessionSummary, _ metadata: SessionMetadata = SessionMetadata(), _ activity: SessionActivity = .idle) -> Bool {
		collection.matches(session, metadata: metadata, activity: activity, now: Sample.now, calendar: calendar)
	}

	@Test func activeExcludesArchivedAndIncludesUnknown() {
		var archived = Sample.session("a")
		archived.isArchived = true
		#expect(!matches(.active, archived))
		#expect(matches(.active, Sample.session("b")))
		#expect(SmartCollection.builtIn.first == .active)
	}

	@Test func hiddenLeavesActiveAndIsListedOnlyUnderHidden() {
		var archived = Sample.session("a")
		archived.isArchived = true
		let hidden = SessionMetadata(isHidden: true)
		#expect(!matches(.active, Sample.session("h"), hidden))
		#expect(matches(.hidden, Sample.session("h"), hidden))
		#expect(!matches(.active, archived))
		#expect(!matches(.hidden, archived))
		#expect(!matches(.hidden, Sample.session("b")))
		#expect(SmartCollection.builtIn.last == .hidden)
		#expect(SmartCollection.builtIn.firstIndex(of: .hidden) == SmartCollection.builtIn.firstIndex(of: .done).map { $0 + 1 })
	}

	@Test func hiddenAskIsNotNeedsYou() {
		var session = Sample.session("a", minutes: 60, ask: "Deploy?")
		#expect(matches(.needsYou, session))
		session.isHidden = true
		#expect(!matches(.needsYou, session, SessionMetadata(isHidden: true)))
		#expect(SessionStatusRules.inactive(session, now: Sample.now).phase == .inactive)
	}

	@Test func predicates() {
		// Sample.now is 2027-01-15 08:00 UTC.
		#expect(matches(.today, Sample.session("a", minutes: 60)))
		#expect(!matches(.today, Sample.session("a", minutes: 9 * 60)))
		#expect(matches(.thisWeek, Sample.session("a", minutes: 6 * 1_440)))
		#expect(!matches(.thisWeek, Sample.session("a", minutes: 8 * 1_440)))
		#expect(matches(.expensive, Sample.session("a", cost: 1.01)))
		#expect(!matches(.expensive, Sample.session("a", cost: 1)))
		#expect(!matches(.expensive, Sample.session("a")))
		#expect(matches(.tagged("ui"), Sample.session("a"), SessionMetadata(tags: ["ui", "bug"])))
		#expect(!matches(.tagged("api"), Sample.session("a"), SessionMetadata(tags: ["ui"])))
		#expect(matches(.pinned, Sample.session("a"), SessionMetadata(isPinned: true)))
		#expect(matches(.done, Sample.session("a"), SessionMetadata(isDone: true)))
		#expect(matches(.running, Sample.session("a", owner: "busy")))
		#expect(!matches(.running, Sample.session("a", owner: "busy"), SessionMetadata(isDone: true)))
		#expect(matches(.needsYou, Sample.session("a"), SessionMetadata(), SessionActivity(needsAttention: true)))
		#expect(!matches(.needsYou, Sample.session("a")))
		#expect(matches(.needsYou, Sample.session("a", minutes: 60, ask: "Deploy?")))
		#expect(!matches(.needsYou, Sample.session("a", minutes: 60, owner: "busy", ask: "Deploy?")))
		#expect(matches(.running, Sample.session("a", minutes: 60, owner: "busy", ask: "Deploy?")))
		#expect(!matches(.needsYou, Sample.session("a", minutes: 60, ask: "Deploy?"), SessionMetadata(isDone: true)))
		#expect(!matches(.needsYou, Sample.session("a", minutes: 15 * 1_440, ask: "Deploy?")))
	}

	@Test func pendingChangesExcludesArchivedAndHidden() {
		let changes = PendingChanges(hasUncommitted: true)
		func pending(_ session: SessionSummary, _ metadata: SessionMetadata = SessionMetadata()) -> Bool {
			SmartCollection.pendingChanges.matches(session, metadata: metadata, activity: .idle, pendingChanges: changes, now: Sample.now)
		}
		var archived = Sample.session("a")
		archived.isArchived = true
		#expect(pending(Sample.session("b")))
		#expect(!pending(archived))
		#expect(!pending(Sample.session("h"), SessionMetadata(isHidden: true)))
	}

	@Test func pendingChangesNeedsSomethingPending() {
		func pending(_ changes: PendingChanges?) -> Bool {
			SmartCollection.pendingChanges.matches(Sample.session("a"), metadata: SessionMetadata(), activity: .idle, pendingChanges: changes, now: Sample.now)
		}
		#expect(pending(PendingChanges(hasUncommitted: true)))
		#expect(pending(PendingChanges(unpushedCount: 2)))
		#expect(!pending(PendingChanges()))
		#expect(!pending(nil))
		#expect(SmartCollection.builtIn.firstIndex(of: .pendingChanges) == SmartCollection.builtIn.firstIndex(of: .running).map { $0 + 1 })
		#expect(SmartCollection.pendingChanges.id == "Pending Changes")
		let sessions = [Sample.session("dirty", cwd: "/r/App"), Sample.session("clean", cwd: "/r/Web"), Sample.session("unknown", cwd: "/r/Docs")]
		let changes = ["/r/App": PendingChanges(unpushedCount: 1), "/r/Web": PendingChanges()]
		let listed = SessionFilter(collection: .pendingChanges).apply(to: sessions, now: Sample.now, metadata: { _ in SessionMetadata() }, activity: { _ in .idle }, pendingChanges: { $0.cwd.flatMap { changes[$0] } })
		#expect(listed.map(\.id) == ["dirty"])
	}

	@Test func builtInsHaveNamesAndSymbols() {
		#expect(SmartCollection.builtIn.count == 11)
		#expect(Set(SmartCollection.builtIn.map(\.id)).count == 11)
		#expect(SmartCollection.builtIn.allSatisfy { !$0.displayName.isEmpty && !$0.symbolName.isEmpty })
		#expect(SmartCollection.tagged("ui").id == "tag:ui")
	}

	@Test func filterCombinesCollectionTagsAndSearch() {
		let sessions = [
			Sample.session("a", cwd: "/r/App", branch: "feature/Login", minutes: 10, title: "Fix login", cost: 2),
			Sample.session("b", cwd: "/r/Web", branch: "main", minutes: 20, title: "Café menu"),
			Sample.session("c", cwd: "/r/App", branch: "main", minutes: 30, title: "Write docs", cost: 3),
		]
		let tags: [String: Set<String>] = ["a": ["ui", "bug"], "b": ["ui"], "c": ["docs"]]
		func run(_ filter: SessionFilter) -> [String] {
			filter.apply(to: sessions, now: Sample.now, metadata: { SessionMetadata(tags: tags[$0.id] ?? []) }, activity: { _ in .idle }).map(\.id)
		}
		#expect(SessionFilter().isEmpty)
		#expect(run(SessionFilter()) == ["a", "b", "c"])
		#expect(run(SessionFilter(searchText: "  LOGIN ")) == ["a"])
		#expect(run(SessionFilter(searchText: "cafe")) == ["b"])
		#expect(run(SessionFilter(searchText: "/r/app")) == ["a", "c"])
		#expect(run(SessionFilter(searchText: "main")) == ["b", "c"])
		#expect(run(SessionFilter(tags: ["ui"])) == ["a", "b"])
		#expect(run(SessionFilter(tags: ["ui", "bug"])) == ["a"])
		#expect(run(SessionFilter(collection: .expensive)) == ["a", "c"])
		#expect(run(SessionFilter(collection: .expensive, tags: ["ui"], searchText: "fix")) == ["a"])
		#expect(run(SessionFilter(collection: .expensive, searchText: "café")).isEmpty)
	}
}
