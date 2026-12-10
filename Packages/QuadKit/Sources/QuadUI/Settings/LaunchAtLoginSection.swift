#if os(macOS)
	import AppKit
	import ServiceManagement
	import SwiftUI

	/// "Launch at login", read from `SMAppService.mainApp` (the user can change it in System Settings too).
	struct LaunchAtLoginSection: View {
		@State private var state = LaunchAtLoginState(SMAppService.mainApp.status)
		@State private var errorText: String?

		var body: some View {
			Section {
				Toggle("Launch at login", isOn: Binding(get: { state.isOn }, set: setEnabled))
				if state.needsApproval {
					HStack {
						Text("Allow QuadNode in System Settings ▸ General ▸ Login Items.").foregroundStyle(.secondary)
						Spacer()
						Button("Open Login Items") { SMAppService.openSystemSettingsLoginItems() }
					}
				}
				if let errorText {
					Text(errorText).foregroundStyle(.failure).lineLimit(1)
				}
			} header: {
				Text("App")
			}
			.task {
				refresh()
				for await _ in NotificationCenter.default.notifications(named: NSApplication.didBecomeActiveNotification) { refresh() }
			}
		}

		private func refresh() {
			state = LaunchAtLoginState(SMAppService.mainApp.status)
		}

		private func setEnabled(_ isOn: Bool) {
			do {
				if isOn { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
				errorText = nil
			} catch {
				errorText = error.localizedDescription
			}
			refresh()
		}
	}
#endif
