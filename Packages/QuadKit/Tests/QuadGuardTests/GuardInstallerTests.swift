import Foundation
import Testing
import QuadModels
@testable import QuadDriver

/// The installer only ever touches a settings file in a temp directory here.
struct GuardInstallerTests {
	/// Other hooks, odd spacing, unicode, escaped strings and keys, nested arrays, a matcher group.
	static let complexSettings = #"""
	{
	  "agentPushNotifEnabled": true,
	  "permissions": {
	    "allow": ["Bash(xcrun simctl:*) — sim", "Read(//tmp/**)"],
	    "deny" : [ ]
	  },
	  "hooks": {
	    "SessionStart": [
	      {
	        "hooks": [
	          { "command": "\"/Users/me/.local/bin/totalrecall-hook.sh\" SessionStart", "type": "command" }
	        ]
	      },
	      {"hooks": [{"command": "\"/Users/me/.local/bin/aihistorykit-mcp\" machine-tag-hook", "type": "command"}]}
	    ],
	    "Stop": [{"hooks":[{"command":"/Users/me/.config/iterm2/cc-status","type":"command"}]}],
	    "PreToolUse": [
	      {"matcher": "Bash", "hooks": [{"type": "command", "command": "echo \"pre\" \\ done"}]}
	    ]
	  },
	  "env": {"A\"B": "xé", "PATH_EXTRA": "/opt/bin"},
	  "model": "opus"
	}

	"""#

	struct Sandbox {
		let directory = FileManager.default.temporaryDirectory.appending(path: "guard-install-\(UUID().uuidString)")
		var settings: URL { directory.appending(path: "settings.json") }
		var helper: URL { directory.appending(path: "App Support/QuadNode/bin/quadnode-guard") }
		var installer: GuardInstaller { GuardInstaller(settingsURL: settings, helperURL: helper) }

		/// A stand-in helper executable to copy.
		func source() throws -> URL {
			let url = directory.appending(path: "source-helper")
			try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
			try Data("#!/bin/sh\nexit 0\n".utf8).write(to: url)
			try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path(percentEncoded: false))
			return url
		}

		func write(_ text: String) throws {
			try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
			try Data(text.utf8).write(to: settings)
		}

		func read() throws -> String { String(decoding: try Data(contentsOf: settings), as: UTF8.self) }
		func remove() { try? FileManager.default.removeItem(at: directory) }
	}

	@Test func installThenUninstallRestoresTheFileExactly() throws {
		let sandbox = Sandbox()
		defer { sandbox.remove() }
		try sandbox.write(Self.complexSettings)
		#expect(!sandbox.installer.isInstalled)
		try sandbox.installer.install(helperSource: try sandbox.source())
		#expect(sandbox.installer.isInstalled)
		#expect(FileManager.default.isExecutableFile(atPath: sandbox.helper.path(percentEncoded: false)))
		let installed = try sandbox.read()
		#expect(try String(decoding: Data(contentsOf: sandbox.settings.appendingPathExtension("bak-quadnode")), as: UTF8.self) == Self.complexSettings)
		let object = try #require(try JSONSerialization.jsonObject(with: Data(installed.utf8)) as? [String: Any])
		let hooks = try #require(object["hooks"] as? [String: [[String: Any]]])
		#expect(hooks["SessionStart"]?.count == 3)
		#expect(hooks["Stop"]?.count == 2)
		#expect(hooks["UserPromptSubmit"]?.count == 1)
		#expect(hooks["PreToolUse"]?.count == 1)
		#expect(hooks["SessionEnd"]?.count == 1)
		#expect(installed.contains(#"\"\#(sandbox.helper.path(percentEncoded: false))\" prompt"#))
		#expect(installed.contains(#"\"\#(sandbox.helper.path(percentEncoded: false))\" session-end"#))
		try sandbox.installer.uninstall()
		#expect(try sandbox.read() == Self.complexSettings)
		#expect(!sandbox.installer.isInstalled)
	}

	@Test func installIsIdempotent() throws {
		let sandbox = Sandbox()
		defer { sandbox.remove() }
		try sandbox.write(Self.complexSettings)
		try sandbox.installer.install(helperSource: try sandbox.source())
		let once = try sandbox.read()
		try sandbox.installer.install(helperSource: try sandbox.source())
		#expect(try sandbox.read() == once)
	}

	@Test func uninstallKeepsChangesMadeMeanwhile() throws {
		let sandbox = Sandbox()
		defer { sandbox.remove() }
		try sandbox.write(Self.complexSettings)
		try sandbox.installer.install(helperSource: try sandbox.source())
		try sandbox.write(try sandbox.read().replacing(#""model": "opus""#, with: #""model": "haiku""#))
		try sandbox.installer.uninstall()
		#expect(try sandbox.read() == Self.complexSettings.replacing(#""model": "opus""#, with: #""model": "haiku""#))
	}

	@Test func missingAndMinimalFiles() throws {
		let sandbox = Sandbox()
		defer { sandbox.remove() }
		try sandbox.installer.install(helperSource: try sandbox.source())
		#expect(sandbox.installer.isInstalled)
		try sandbox.installer.uninstall()
		#expect(try sandbox.read() == "{}")
		try sandbox.write("{\n  \"model\": \"opus\"\n}\n")
		try sandbox.installer.install(helperSource: try sandbox.source())
		#expect(sandbox.installer.isInstalled)
		try sandbox.installer.uninstall()
		#expect(try sandbox.read() == "{\n  \"model\": \"opus\"\n}\n")
	}

	@Test func invalidSettingsAreLeftAlone() throws {
		let sandbox = Sandbox()
		defer { sandbox.remove() }
		try sandbox.write("{ \"hooks\": [ oops")
		#expect(throws: GuardInstallerError.settingsNotEditable) { try sandbox.installer.install(helperSource: try sandbox.source()) }
		#expect(try sandbox.read() == "{ \"hooks\": [ oops")
		#expect(throws: GuardInstallerError.helperMissing) { try sandbox.installer.install(helperSource: sandbox.directory.appending(path: "nope")) }
	}
}
