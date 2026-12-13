import SwiftUI
import QuadModels

/// Asks the user to allow or deny one `can_use_tool` request. Shows the tool, the CLI's
/// title/description/reason, and the payload; Bash commands can be edited before allowing.
public struct ApprovalCard: View {
	let request: PermissionRequest
	/// Requests waiting behind this one.
	let queuedCount: Int
	/// A request of a session on another Mac: only Allow (once) and Deny, no editing or always-allow.
	let isRemote: Bool
	let onDecision: (PermissionDecision) -> Void
	@State private var denyMessage = ""
	@State private var editedCommand: String?

	public init(approval: PendingApproval, queuedCount: Int, onDecision: @escaping (PermissionDecision) -> Void) {
		self.init(request: approval.request, queuedCount: queuedCount, isRemote: false, onDecision: onDecision)
	}

	init(request: PermissionRequest, queuedCount: Int, isRemote: Bool, onDecision: @escaping (PermissionDecision) -> Void) {
		self.request = request
		self.queuedCount = queuedCount
		self.isRemote = isRemote
		self.onDecision = onDecision
	}

	public var body: some View {
		VStack(alignment: .leading) {
			ApprovalHeader(request: request, queuedCount: queuedCount)
			ApprovalPayloadView(request: request, editedCommand: $editedCommand)
			HStack {
				TextField("Reason for denying (optional)", text: $denyMessage)
					.textFieldStyle(.roundedBorder)
					.onSubmit(deny)
				Button("Deny", role: .destructive, action: deny)
					.keyboardShortcut(.escape, modifiers: [])
					.help("Don’t let the agent do this (Esc).")
				if !isRemote {
					if case .bash = request.payload, editedCommand == nil {
						Button("Edit Command…") { editedCommand = ToolDisplay.command(in: request.input) }
							.help("Change the command before allowing it.")
					}
					AlwaysAllowControl(suggestions: request.suggestions) { allow(always: [$0.json]) }
				}
				Button(editedCommand == nil ? "Allow" : "Allow Edited") { allow() }
					.keyboardShortcut(.return, modifiers: [.command, .shift])
					.buttonStyle(.borderedProminent)
					.help(editedCommand == nil ? "Let the agent do this once (⇧⌘↩)." : "Run the edited command instead (⇧⌘↩).")
			}
		}
		.padding()
		.cardSurface(emphasis: .needsYou)
	}

	/// Allows with the (possibly edited) input; `always` carries the chosen permission suggestions.
	private func allow(always: [JSONValue] = []) {
		guard case .bash = request.payload, let editedCommand, case .object(var input) = request.input else {
			onDecision(.allow(updatedInput: request.input, updatedPermissions: always))
			return
		}
		input["command"] = .string(editedCommand)
		onDecision(.allow(updatedInput: .object(input), updatedPermissions: always))
	}

	private func deny() {
		let message = denyMessage.trimmingCharacters(in: .whitespacesAndNewlines)
		onDecision(.deny(message: message.isEmpty ? "The user denied this tool call." : message))
	}
}

/// Tool name, the CLI's explanation, and the queue position.
struct ApprovalHeader: View {
	let request: PermissionRequest
	let queuedCount: Int

	/// Title, description and reason without ANSI escapes or repeats. A Bash description is left out:
	/// the command view below already shows it.
	static func explanation(_ request: PermissionRequest) -> [String] {
		var seen = Set<String>()
		let bashDescription = request.input["description"]?.stringValue
		return [request.title, request.description, request.decisionReason].compactMap { $0?.strippingANSI }
			.filter { $0 != bashDescription && seen.insert($0).inserted }
	}

	var body: some View {
		VStack(alignment: .leading) {
			HStack {
				Label("Allow \(request.displayName ?? request.toolName)?", systemImage: "hand.raised.fill")
					.font(.headline)
					.foregroundStyle(.needsYou)
				Spacer()
				if request.agentId != nil {
					Text("Subagent").font(.caption).foregroundStyle(.secondary)
				}
				if queuedCount > 0 {
					Text("\(queuedCount) more waiting").font(.caption).foregroundStyle(.secondary)
				}
			}
			ForEach(Self.explanation(request), id: \.self) { line in
				Text(line)
					.font(.callout)
					.textSelection(.enabled)
			}
			if let blockedPath = request.blockedPath {
				Label(ToolDisplay.abbreviate(blockedPath), systemImage: "lock")
					.font(.caption.monospaced())
					.foregroundStyle(.secondary)
			}
		}
	}
}
