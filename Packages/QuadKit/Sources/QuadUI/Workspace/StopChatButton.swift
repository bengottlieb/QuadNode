import SwiftUI

/// Removes a chat whose process exited with an error from "Running in QuadNode".
struct DismissChatButton: View {
	let workspace: Workspace
	let chat: ChatModel

	var body: some View {
		Button("Dismiss", systemImage: "xmark.circle") {
			Task { await workspace.remove(chat) }
		}
		.help("Remove this exited session from Running in QuadNode")
	}
}

/// Stops a chat running in QuadNode and removes it from the sidebar's running section.
public struct StopChatButton: View {
	let workspace: Workspace
	let chat: ChatModel?

	public init(workspace: Workspace, chat: ChatModel?) {
		self.workspace = workspace
		self.chat = chat
	}

	public var body: some View {
		Button("Stop Session", systemImage: "stop.circle") {
			guard let chat else { return }
			Task { await workspace.close(chat) }
		}
		.disabled(chat == nil)
	}
}
