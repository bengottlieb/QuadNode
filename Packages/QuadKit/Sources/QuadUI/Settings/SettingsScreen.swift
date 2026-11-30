import SwiftUI
import SharedSettings

/// App settings (⌘,): which `claude` executable to run and the defaults for new sessions.
public struct SettingsScreen: View {
	@Setting(ExecutablePathSetting.self) private var executablePath
	@Setting(DefaultModelSetting.self) private var model
	@Setting(PermissionModeSetting.self) private var permissionMode
	@State private var isChoosingExecutable = false

	public init() {}

	public var body: some View {
		Form {
			Section {
				LabeledContent("Agent executable") {
					HStack {
						TextField("Agent executable", text: $executablePath, prompt: Text("Found on your login PATH"))
							.labelsHidden()
						Button("Choose…") { isChoosingExecutable = true }
					}
				}
			} footer: {
				Text("Leave empty to use `claude` from your login shell's PATH.").foregroundStyle(.secondary)
			}
			Section {
				TextField("Default model", text: $model, prompt: Text("Agent default"))
				Picker("Permission mode", selection: $permissionMode) {
					ForEach(AgentSettings.permissionModes, id: \.value) { mode in
						Text(mode.name).tag(mode.value)
					}
				}
			} header: {
				Text("New sessions")
			}
			#if os(macOS)
				GuardSettingsSection()
			#endif
		}
		.formStyle(.grouped)
		.fileImporter(isPresented: $isChoosingExecutable, allowedContentTypes: [.unixExecutable, .item]) { result in
			if case .success(let url) = result { executablePath = url.path(percentEncoded: false) }
		}
	}
}

#Preview {
	SettingsScreen()
}
