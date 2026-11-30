import Foundation
import Testing
import QuadModels
@testable import QuadDriver

extension GuardInstallerTests {
	/// An install from before SessionEnd existed counts as not installed; installing adds only that hook.
	@Test func olderInstallGetsTheSessionEndHook() throws {
		let sandbox = Sandbox()
		defer { sandbox.remove() }
		try sandbox.write(Self.complexSettings)
		try sandbox.installer.install(helperSource: try sandbox.source())
		let full = try sandbox.read()
		try sandbox.installer.uninstall()
		var editor = try HookSettingsEditor(data: Data(Self.complexSettings.utf8))
		for event in ConversationGuard.Event.allCases where event != .sessionEnd {
			try editor.append(sandbox.installer.entry(for: event), to: event.hookEventName)
		}
		try sandbox.write(String(decoding: editor.data, as: UTF8.self))
		#expect(!sandbox.installer.isInstalled)
		try sandbox.installer.install(helperSource: try sandbox.source())
		#expect(sandbox.installer.isInstalled)
		#expect(try sandbox.read() == full)
		try sandbox.installer.uninstall()
		#expect(try sandbox.read() == Self.complexSettings)
	}
}
