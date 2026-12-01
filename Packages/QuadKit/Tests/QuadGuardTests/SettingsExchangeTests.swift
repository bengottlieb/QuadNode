import Foundation
import Testing
@testable import QuadDriver

struct SettingsExchangeTests {
	typealias Sandbox = GuardInstallerTests.Sandbox

	@Test(arguments: [false, true]) func externalWriteBetweenVerificationAndSwapIsRestored(replaced: Bool) throws {
		let sandbox = Sandbox()
		defer { sandbox.remove() }
		try sandbox.write(#"{"model":"A"}"#)
		let target = sandbox.settings
		let proposed = Data(#"{"hooks":{}}"#.utf8)
		let original = try #require(try SettingsSnapshot.read(target))
		let staged = try GuardSettingsFile.stage(proposed, beside: target, mode: 0o600)
		#expect(try SettingsSnapshot.isCurrent(original, at: target))
		let userEdit = Data(#"{"model":"B"}"#.utf8)
		if replaced {
			try userEdit.write(to: target, options: .atomic)
		} else {
			let handle = try FileHandle(forWritingTo: target)
			try handle.write(contentsOf: userEdit)
			try handle.close()
		}
		#expect(throws: GuardInstallerError.settingsChanged) {
			try SettingsExchange.replace(original, at: target, with: staged, data: proposed)
		}
		#expect(try Data(contentsOf: target) == userEdit)
		#expect(!FileManager.default.fileExists(atPath: staged.path))
	}

	@Test func secondExternalWriteDuringRecoveryKeepsBothVersions() throws {
		let sandbox = Sandbox()
		defer { sandbox.remove() }
		try sandbox.write("first edit")
		let target = sandbox.settings
		let proposed = Data("guard edit".utf8)
		let staged = try GuardSettingsFile.stage(proposed, beside: target, mode: 0o600)
		let snapshot = try #require(try SettingsSnapshot.read(staged))
		#expect(renamex_np(staged.path, target.path, UInt32(RENAME_SWAP)) == 0)
		try Data("second edit".utf8).write(to: target, options: .atomic)
		#expect(SettingsExchange.restore(target: target, displaced: staged, proposed: snapshot.info, data: proposed) == .savedConflictingSettings(staged))
		#expect(try Data(contentsOf: target) == Data("second edit".utf8))
		#expect(try Data(contentsOf: staged) == Data("first edit".utf8))
	}

	@Test func backingUpHardLinkedSettingsLeavesOtherLinkPermissionsAlone() throws {
		let sandbox = Sandbox()
		defer { sandbox.remove() }
		try sandbox.write("{}")
		let alias = sandbox.directory.appending(path: "shared.json")
		#expect(chmod(sandbox.settings.path, 0o640) == 0)
		#expect(link(sandbox.settings.path, alias.path) == 0)
		try sandbox.installer.install(helperSource: try sandbox.source())
		#expect(try FileManager.default.attributesOfItem(atPath: alias.path)[.posixPermissions] as? Int == 0o640)
		#expect(try FileManager.default.attributesOfItem(atPath: sandbox.settings.path + ".bak-quadnode")[.posixPermissions] as? Int == 0o600)
		#expect(try Data(contentsOf: alias) == Data("{}".utf8))
	}

	@Test func lateWriteThroughOldDescriptorAppearsInTheBackup() throws {
		let sandbox = Sandbox()
		defer { sandbox.remove() }
		try sandbox.write("{}")
		let oldFile = try FileHandle(forWritingTo: sandbox.settings)
		try sandbox.installer.install(helperSource: try sandbox.source())
		let lateEdit = Data(#"{"model":"B"}"#.utf8)
		try oldFile.write(contentsOf: lateEdit)
		try oldFile.close()
		#expect(try Data(contentsOf: sandbox.settings.appendingPathExtension("bak-quadnode")) == lateEdit)
		#expect(sandbox.installer.isInstalled)
	}
}
