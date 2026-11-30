import Foundation
import QuadModels

#if DEBUG
	/// Fixture-backed data for `#Preview`s.
	enum PreviewData {
		/// The sample transcript followed by the recorded turn up to its permission requests.
		static var conversation: [ChatItem] { fold.items }

		static var toolCalls: [ToolCall] {
			conversation.compactMap { if case .tool(let call) = $0.kind { call } else { nil } }
		}

		static var approvals: [PendingApproval] { fold.pendingApprovals }

		private static var fold: ChatFold {
			var fold = ChatFold(history: Conversation(sessionId: "preview", entries: DemoFixtures.entries(DemoFixtures.transcript)).items)
			fold.appendUserText(DemoFixtures.prompt)
			DemoFixtures.messages(DemoFixtures.turnUntilApproval).forEach { fold.apply($0) }
			return fold
		}
	}
#endif
