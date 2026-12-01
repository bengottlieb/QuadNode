import Foundation
import Testing
import QuadModels
@testable import QuadUI

struct FileChangesTests {
	@Test func groupsEditsByFileWithTheirTurns() async {
		let files = FileChanges.changes(await TourRows.rows())
		#expect(files.map { URL(filePath: $0.path).lastPathComponent } == ["Footer.tsx", "routes.ts", "Footer.test.tsx", "Header.tsx"])
		#expect(files.map { $0.changes.map(\.turnNumber) } == [[2], [2], [2, 2], [3]])
		#expect(files[2].changes.map(\.toolName) == ["Write", "Edit"])
		#expect(files[1].added == 3 && files[1].removed == 0)
		#expect(files[3].changes.first?.turnId == TranscriptTurn.turns(await TourRows.rows())[2].id)
	}

	@Test func failedEditsAreLeftOutAndMultiEditsSplit() {
		let edit: JSONValue = ["file_path": "/p/A.swift", "old_string": "a", "new_string": "b"]
		let multi: JSONValue = ["file_path": "/p/B.swift", "edits": [["old_string": "1", "new_string": "2"], ["old_string": "3", "new_string": "4\n5"]]]
		let rows = [
			TourRows.prompt("p", "Edit", at: 0),
			TourRows.tool("e1", "Edit", edit, at: 1, finished: 2, isError: true),
			TourRows.tool("e2", "MultiEdit", multi, at: 3, finished: 4),
		]
		let files = FileChanges.changes(rows)
		#expect(files.map(\.path) == ["/p/B.swift"])
		#expect(files.first?.changes.map(\.id) == ["e2#0", "e2#1"])
		#expect(files.first?.added == 3)
	}
}
