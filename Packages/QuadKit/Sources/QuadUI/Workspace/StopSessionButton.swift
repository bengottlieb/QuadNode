import SwiftUI

/// Removes a hosted session whose process exited with an error from "Running in QuadNode".
struct DismissSessionButton: View {
	let workspace: Workspace
	let hosted: HostedSession

	var body: some View {
		Button("Dismiss", systemImage: "xmark.circle") {
			Task { await workspace.remove(hosted) }
		}
		.help("Remove this exited session from Running in QuadNode")
	}
}

/// Stops a hosted session running in QuadNode and removes it from the sidebar's running section.
public struct StopSessionButton: View {
	let workspace: Workspace
	let hosted: HostedSession?

	public init(workspace: Workspace, hosted: HostedSession?) {
		self.workspace = workspace
		self.hosted = hosted
	}

	public var body: some View {
		Button("Stop Session", systemImage: "stop.circle") {
			guard let hosted else { return }
			Task { await workspace.close(hosted) }
		}
		.disabled(hosted == nil)
	}
}
