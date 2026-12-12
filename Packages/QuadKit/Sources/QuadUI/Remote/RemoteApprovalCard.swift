import SwiftUI
import QuadModels

/// The first pending approval of a session on another Mac, above the remote composer: Allow / Deny only. An
/// AskUserQuestion request shows its question card without buttons: it's answered on its own Mac.
struct RemoteApprovalCard: View {
	let approval: SessionLiveState.Approval
	let queuedCount: Int
	let decide: (PermissionDecision) -> Void

	var body: some View {
		Group {
			if let ask = approval.request.askUserQuestion {
				AskUserQuestionCard(id: nil, ask: ask, result: nil)
			} else {
				ApprovalCard(request: approval.request, queuedCount: queuedCount, isRemote: true, onDecision: decide)
			}
		}
		.id(approval.requestID)
		.padding(.horizontal)
	}
}
