import Foundation
import Testing
import QuadModels
@testable import QuadUI

/// The hosted session keeps the CLI's latest suggestion until a prompt is sent, and the composer offers it only over
/// an empty field while no turn runs, so it never replaces what the user typed or suggests mid-turn.
struct PromptSuggestionFoldTests {
	@Test func keptUntilTheNextPrompt() throws {
		var fold = TranscriptFold()
		let line = #"{"type":"prompt_suggestion","suggestion":"yes, add logging","uuid":"u1","session_id":"s1"}"#
		fold.apply(try JSONLines.decode(StreamMessage.self, from: Data(line.utf8)))
		#expect(fold.promptSuggestion == "yes, add logging")
		fold.appendUserText("no thanks")
		#expect(fold.promptSuggestion == nil)
	}

	@Test func offeredOnlyOverAnEmptyIdleField() {
		#expect(ComposerSuggestion.shown("push it", draft: "", isTurnRunning: false) == "push it")
		#expect(ComposerSuggestion.shown("push it", draft: "p", isTurnRunning: false) == nil)
		#expect(ComposerSuggestion.shown("push it", draft: "", isTurnRunning: true) == nil)
		#expect(ComposerSuggestion.shown(nil, draft: "", isTurnRunning: false) == nil)
	}
}
