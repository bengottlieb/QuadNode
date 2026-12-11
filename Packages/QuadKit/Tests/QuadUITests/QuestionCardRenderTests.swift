#if os(macOS)
	import AppKit
	import SwiftUI
	import Testing
	import QuadModels
	@testable import QuadUI

	/// Renders the question card a session another app has open offers (`PromptAnswerQuestionCard`) to PNGs for
	/// eyeballing: an option chosen with the takeover button on and the warning, and the button off with its reason.
	/// Skipped unless `QUADNODE_QUESTION_RENDER_DIR` names the output folder.
	@MainActor struct QuestionCardRenderTests {
		nonisolated static let outputDirectory = ProcessInfo.processInfo.environment["QUADNODE_QUESTION_RENDER_DIR"]

		static let ask = AskUserQuestion(toolName: "AskUserQuestion", input: .object(["questions": .array([.object([
			"question": .string("Three shipped templates trip the new contrast warning. How should we handle it?"),
			"header": .string("Templates"),
			"options": .array([
				.object(["label": .string("3:1 bar, nudge 2 keys (Recommended)"), "description": .string("Warn below 3:1 for every part and darken two keys slightly.")]),
				.object(["label": .string("Keep 4.5:1, recolour all 3"), "description": .string("One standard everywhere; the keys get clearly darker colours.")]),
				.object(["label": .string("Keep 4.5:1, leave templates"), "description": .string("No colour changes; the templates show a warning.")]),
			]),
		])])]))!

		@Test(.enabled(if: outputDirectory != nil)) func renderCards() throws {
			var chosen = QuestionChoices()
			chosen.pick("3:1 bar, nudge 2 keys (Recommended)", question: 0, isMultiple: false)
			let available = NextPromptRoute.available(WrapUpResponder(isEnabled: true, caption: TakeOverBlocker.questionWarning(app: "Desktop app")) { _ in nil })
			try render(PromptAnswerQuestionCard(ask: Self.ask, route: available, choices: chosen), to: "question-card-enabled.png")
			let blocked = NextPromptRoute.unavailable("Control from other Macs is off on MacBook Pro 14.")
			try render(PromptAnswerQuestionCard(ask: Self.ask, route: blocked, choices: chosen), to: "question-card-disabled.png")
		}

		private func render(_ card: some View, to name: String) throws {
			let host = NSHostingView(rootView: card.padding().frame(width: 640).background(Color(nsColor: .windowBackgroundColor)))
			let window = NSWindow(contentRect: NSRect(origin: .zero, size: host.fittingSize), styleMask: [.borderless], backing: .buffered, defer: false)
			window.contentView = host
			host.frame = NSRect(origin: .zero, size: host.fittingSize)
			host.layoutSubtreeIfNeeded()
			let bitmap = try #require(host.bitmapImageRepForCachingDisplay(in: host.bounds))
			host.cacheDisplay(in: host.bounds, to: bitmap)
			let data = try #require(bitmap.representation(using: .png, properties: [:]))
			try data.write(to: URL(filePath: try #require(Self.outputDirectory)).appending(path: name))
		}
	}
#endif
