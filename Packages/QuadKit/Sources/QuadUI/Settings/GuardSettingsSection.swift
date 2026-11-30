import SwiftUI
#if os(macOS)
import QuadDriver
#endif

#if os(macOS)
	/// The conversation guard's on/off state. The source of truth is the CLI's settings file:
	/// on means all our hooks are registered there.
	@MainActor @Observable final class GuardSettingsModel {
		private(set) var isInstalled = false
		private(set) var isWorking = false
		private(set) var error: String?
		let installer: GuardInstaller
		let helperSource: URL

		init(installer: GuardInstaller = GuardInstaller(), helperSource: URL = GuardInstaller.bundledHelperURL) {
			self.installer = installer
			self.helperSource = helperSource
		}

		/// The helper ships inside the app; without it (e.g. a bare package build) the guard can't be installed.
		private(set) var isAvailable = false

		func refresh() async {
			isInstalled = await Self.check(installer)
			isAvailable = await Self.helperExists(helperSource)
		}

		func setInstalled(_ install: Bool) async {
			isWorking = true
			defer { isWorking = false }
			do {
				try await Self.apply(install, installer: installer, helperSource: helperSource)
				error = nil
			} catch {
				self.error = error.localizedDescription
			}
			await refresh()
		}

		@concurrent private static func check(_ installer: GuardInstaller) async -> Bool {
			installer.isInstalled
		}

		@concurrent private static func helperExists(_ helper: URL) async -> Bool {
			FileManager.default.isExecutableFile(atPath: helper.path(percentEncoded: false))
		}

		@concurrent private static func apply(_ install: Bool, installer: GuardInstaller, helperSource: URL) async throws {
			if install { try installer.install(helperSource: helperSource) } else { try installer.uninstall() }
		}
	}

	/// Settings section with the guard's toggle and what it does; `isHighlighted` tints the toggle's row (after a
	/// link elsewhere opened Settings here).
	struct GuardSettingsSection: View {
		let isHighlighted: Bool
		@State private var model = GuardSettingsModel()
		@ScaledMetric private var highlightInset = 6

		var body: some View {
			Section {
				Toggle("Conversation guard", isOn: Binding(get: { model.isInstalled }, set: { value in Task { await model.setInstalled(value) } }))
					.disabled(model.isWorking || !model.isAvailable)
					.padding(highlightInset)
					.background(isHighlighted ? Color.accentColor.opacity(0.2) : .clear, in: .rect(cornerRadius: highlightInset))
					.padding(-highlightInset)
				if let error = model.error {
					Label(error, systemImage: "exclamationmark.triangle.fill")
						.foregroundStyle(.red)
				}
			} footer: {
				Text("Stops a prompt when another app has added turns to the conversation since it was loaded, so the transcript doesn't silently fork. Applies to all agent sessions on this Mac, including other apps.")
					.foregroundStyle(.secondary)
			}
			.task { await model.refresh() }
		}
	}
#endif
