import Foundation
import Testing
@testable import QuadDriver

/// `GuardInstaller.isHelperCurrent`: the installed helper is the bundled one, byte for byte. Temp files only.
struct HelperCurrentTests {
	@Test func comparesTheInstalledHelperWithTheBundledOne() throws {
		let directory = FileManager.default.temporaryDirectory.appending(path: "helper-current-\(UUID().uuidString)")
		try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
		defer { try? FileManager.default.removeItem(at: directory) }
		let installed = directory.appending(path: "installed")
		let bundled = directory.appending(path: "bundled")
		let installer = GuardInstaller(settingsURL: directory.appending(path: "settings.json"), helperURL: installed)
		try Data("helper v2".utf8).write(to: bundled)
		#expect(!installer.isHelperCurrent(bundled: bundled))
		try Data("helper v1".utf8).write(to: installed)
		#expect(!installer.isHelperCurrent(bundled: bundled))
		try Data("helper v2".utf8).write(to: installed)
		#expect(installer.isHelperCurrent(bundled: bundled))
		#expect(!installer.isHelperCurrent(bundled: directory.appending(path: "missing")))
	}
}

extension HelperCurrentTests {
	/// At launch an outdated helper is recopied, only while the guard is installed; the settings file stays as it was.
	@Test func refreshRecopiesAnOutdatedHelperOnlyWhenInstalled() throws {
		let sandbox = GuardInstallerTests.Sandbox()
		defer { sandbox.remove() }
		let source = try sandbox.source()
		try sandbox.write(GuardInstallerTests.complexSettings)
		try FileManager.default.createDirectory(at: sandbox.helper.deletingLastPathComponent(), withIntermediateDirectories: true)
		try Data("old helper".utf8).write(to: sandbox.helper)
		#expect(try !sandbox.installer.refreshHelperIfOutdated(helperSource: source))
		#expect(try Data(contentsOf: sandbox.helper) == Data("old helper".utf8))
		try sandbox.installer.install(helperSource: source)
		let settings = try sandbox.read()
		try Data("old helper".utf8).write(to: sandbox.helper)
		#expect(!sandbox.installer.isHelperCurrent(bundled: source))
		#expect(try sandbox.installer.refreshHelperIfOutdated(helperSource: source))
		#expect(sandbox.installer.isHelperCurrent(bundled: source))
		#expect(FileManager.default.isExecutableFile(atPath: sandbox.helper.path(percentEncoded: false)))
		#expect(try !sandbox.installer.refreshHelperIfOutdated(helperSource: source))
		#expect(try sandbox.read() == settings)
	}
}
