import Foundation
import Testing
@testable import QuadDriver

struct GuardSettingsFileTests {
	typealias Sandbox = GuardInstallerTests.Sandbox

	@Test func unreadableSettingsAreNeverReplacedOrBackedUp() throws {
		let sandbox = Sandbox()
		defer { sandbox.remove() }
		try sandbox.write(GuardInstallerTests.complexSettings)
		let source = try sandbox.source()
		let path = sandbox.settings.path
		guard chmod(path, 0) == 0 else { throw CocoaError(.fileWriteNoPermission) }
		defer { chmod(path, 0o600) }
		#expect(throws: (any Error).self) { try sandbox.installer.install(helperSource: source) }
		#expect(throws: (any Error).self) { try sandbox.installer.uninstall() }
		#expect(!FileManager.default.fileExists(atPath: sandbox.settings.appendingPathExtension("bak-quadnode").path))
		chmod(path, 0o600)
		#expect(try sandbox.read() == GuardInstallerTests.complexSettings)
	}

	@Test(arguments: [0o600, 0o640, 0o400]) func backupAndReplacementKeepPrivatePermissions(mode: Int) throws {
		let sandbox = Sandbox()
		defer { sandbox.remove() }
		try sandbox.write("{}")
		let target = sandbox.directory.appending(path: "actual.json")
		try FileManager.default.moveItem(at: sandbox.settings, to: target)
		try FileManager.default.createSymbolicLink(at: sandbox.settings, withDestinationURL: target)
		#expect(chmod(target.path, mode_t(mode)) == 0)
		try sandbox.installer.install(helperSource: try sandbox.source())
		#expect(sandbox.installer.isInstalled)
		#expect(try FileManager.default.destinationOfSymbolicLink(atPath: sandbox.settings.path) == target.path)
		let backup = target.appendingPathExtension("bak-quadnode")
		let metadata = try FileManager.default.attributesOfItem(atPath: backup.path)
		#expect(metadata[.posixPermissions] as? Int == (mode & 0o600))
		#expect(try FileManager.default.attributesOfItem(atPath: target.path)[.posixPermissions] as? Int == mode)
		#expect(try Data(contentsOf: backup) == Data("{}".utf8))
	}
	@Test(arguments: ["created", "replaced", "edited"]) func externalEditSurvivesTheHookUpdate(change: String) throws {
		let sandbox = Sandbox()
		defer { sandbox.remove() }
		if change != "created" { try sandbox.write(#"{"model":"A"}"#) }
		let latest = Data(#"{"model":"B"}"#.utf8)
		#expect(throws: GuardInstallerError.settingsChanged) {
			try GuardSettingsFile.edit(at: sandbox.settings, createDirectory: true) { _ in
				if change == "edited" {
					let handle = try FileHandle(forWritingTo: sandbox.settings)
					try handle.write(contentsOf: latest)
					try handle.close()
				} else {
					try latest.write(to: sandbox.settings, options: .atomic)
				}
				return Data(#"{"hooks":{}}"#.utf8)
			}
		}
		#expect(try Data(contentsOf: sandbox.settings) == latest)
		#expect(!FileManager.default.fileExists(atPath: sandbox.settings.appendingPathExtension("bak-quadnode").path))
	}

	@Test func simultaneousInstallersEachRetainTheOthersHooks() async throws {
		let sandbox = Sandbox()
		defer { sandbox.remove() }
		let source = try sandbox.source()
		let installers = (0..<6).map { i in
			GuardInstaller(settingsURL: sandbox.settings, helperURL: sandbox.directory.appending(path: "bin/guard-\(i)"))
		}
		try await withThrowingTaskGroup(of: Void.self) { group in
			for installer in installers { group.addTask { try installer.install(helperSource: source) } }
			try await group.waitForAll()
		}
		let allInstalled = installers.allSatisfy(\.isInstalled)
		#expect(allInstalled)
	}
}
