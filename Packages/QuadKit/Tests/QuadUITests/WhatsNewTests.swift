import Foundation
import Testing
@testable import QuadUI

/// Version order, which release notes show, and the first-launch rule.
struct WhatsNewTests {
	let notes = WhatsNewNotes(markdown: """
	Intro text is ignored.

	## 1.10
	- Ten

	## 1.2.1
	- Two point one

	## 1.2
	- Two
	""")

	struct Outcome: Equatable {
		let showAfter: String?
		let record: String?
		init(_ showAfter: String?, _ record: String?) { self.showAfter = showAfter; self.record = record }
	}

	func launch(current: String, lastSeen: String, notes: WhatsNewNotes) -> Outcome {
		let launch = WhatsNewLaunch(current: current, lastSeen: lastSeen, notes: notes)
		return Outcome(launch.showAfter, launch.record)
	}

	@Test func comparesVersionsNumerically() {
		#expect(AppVersion("1.10") > AppVersion("1.9"))
		#expect(AppVersion("1.2") == AppVersion("1.2.0"))
		#expect(AppVersion("1.2.1") > AppVersion("1.2"))
		#expect(AppVersion("2") > AppVersion("1.99.99"))
		#expect(!(AppVersion("0.1.0") < AppVersion("0.1")))
	}

	@Test func parsesSectionsInFileOrder() {
		#expect(notes.sections.map(\.version) == ["1.10", "1.2.1", "1.2"])
		#expect(notes.sections[0].markdown == "## 1.10\n- Ten")
	}

	@Test func showsOnlySectionsNewerThanTheLastSeen() {
		#expect(notes.sections(after: "1.2").map(\.version) == ["1.10", "1.2.1"])
		#expect(notes.sections(after: "1.10").isEmpty)
		#expect(notes.sections(after: nil).count == 3)
		#expect(WhatsNewNotes.markdown(notes.sections(after: "1.2.1")) == "## 1.10\n- Ten")
	}

	@Test func firstLaunchRecordsTheVersionAndShowsNothing() {
		#expect(launch(current: "1.10", lastSeen: "", notes: notes) == Outcome(nil, "1.10"))
	}

	@Test func anUpdateShowsTheNotesSinceTheLastSeenVersion() {
		#expect(launch(current: "1.10", lastSeen: "1.2", notes: notes) == Outcome("1.2", "1.10"))
	}

	@Test func sameOrOlderVersionDoesNothing() {
		#expect(launch(current: "1.10", lastSeen: "1.10", notes: notes) == Outcome(nil, nil))
		#expect(launch(current: "1.2", lastSeen: "1.10", notes: notes) == Outcome(nil, nil))
	}

	@Test func anUpdateWithoutNotesRecordsButShowsNothing() {
		#expect(launch(current: "1.11", lastSeen: "1.10", notes: notes) == Outcome(nil, "1.11"))
	}

	@Test func bundledNotesHaveTheCurrentVersion() {
		#expect(WhatsNewNotes.bundled.sections.first?.version == "0.2.0")
	}
}
