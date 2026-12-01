#if os(macOS)
	import AppKit
	import SwiftUI
	import Testing
	import QuadModels
	@testable import QuadUI

	private actor ApprovalBackend: SessionBackend {
		nonisolated let messages = AsyncStream<StreamMessage> { _ in }
		var response: StdinMessage?
		func start() async throws {}
		func send(_ message: StdinMessage) async throws { response = message }
		func interrupt() async throws {}
		func shutdown() async throws {}
		func exitProblem() async -> String? { nil }
	}

	@MainActor struct ApprovalCardIdentityTests {
		@Test func advancingTheQueueDiscardsThePreviousCommandEditor() async throws {
			_ = NSApplication.shared
			let hosted = HostedSession(workingDirectory: nil)
			let backend = ApprovalBackend()
			await hosted.run(backend)
			for id in ["first", "second"] {
				let line = #"{"type":"control_request","request_id":"\#(id)","request":{"subtype":"can_use_tool","tool_name":"Bash","tool_use_id":"\#(id)","input":{"command":"echo \#(id)"}}}"#
				hosted.fold.apply(try JSONLines.decode(StreamMessage.self, from: line))
			}
			let host = NSHostingView(rootView: HostedSessionScreen(model: hosted))
			let window = NSWindow(contentRect: NSRect(x: -3000, y: -3000, width: 900, height: 500), styleMask: [.borderless], backing: .buffered, defer: false)
			window.contentView = host
			window.orderFrontRegardless()
			defer { window.orderOut(nil) }
			// Enable the test process's SwiftUI accessibility tree without requesting system accessibility access.
			NSApp.accessibilitySetValue(true, forAttribute: .init(rawValue: "AXEnhancedUserInterface"))
			window.displayIfNeeded()

			let edit = try #require(await button("Edit Command…", in: host))
			#expect((edit as AnyObject).accessibilityPerformPress?() == true)
			#expect(await button("Allow Edited", in: host) != nil)
			hosted.fold.resolveApproval("first")
			#expect(await button("Edit Command…", in: host) != nil)
			let allow = try #require(await button("Allow", in: host))
			#expect((allow as AnyObject).accessibilityPerformPress?() == true)
			for _ in 0..<30 where await backend.response == nil { try await Task.sleep(for: .milliseconds(20)) }
			guard case .permissionResponse(let id, .allow(let input, _)) = await backend.response else {
				Issue.record("Expected a tool approval")
				return
			}
			#expect(id == "second")
			#expect(input?["command"]?.stringValue == "echo second")
			await hosted.stop()
		}

		private func button(_ label: String, in host: NSView) async -> NSObject? {
			for _ in 0..<30 {
				host.layoutSubtreeIfNeeded()
				if let found = find(label, among: host.accessibilityChildren() ?? []) { return found }
				try? await Task.sleep(for: .milliseconds(20))
			}
			return nil
		}

		private func find(_ label: String, among children: [Any]) -> NSObject? {
			for case let element as NSObject in children {
				let node = element as AnyObject
				if node.accessibilityRole?() == .button, node.accessibilityLabel?() == label || node.accessibilityTitle?() == label { return element }
				if let found = find(label, among: node.accessibilityChildren?() ?? []) { return found }
			}
			return nil
		}
	}
#endif
