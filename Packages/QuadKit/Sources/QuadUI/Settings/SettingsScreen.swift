import SwiftUI
import QuadModels
import SharedSettings

/// App settings (⌘,). Scrolls to and briefly highlights the section another window asked for (`SettingsFocus`).
public struct SettingsScreen: View {
	@State private var highlighted: SettingsFocus.Target?

	public init() {}

	public var body: some View {
		ScrollViewReader { proxy in
			SettingsForm(highlighted: highlighted)
				.onAppear { reveal(SettingsFocus.shared.target, proxy: proxy) }
				.onChange(of: SettingsFocus.shared.target) { _, target in reveal(target, proxy: proxy) }
		}
	}

	private func reveal(_ target: SettingsFocus.Target?, proxy: ScrollViewProxy) {
		guard let target else { return }
		SettingsFocus.shared.target = nil
		withAnimation { proxy.scrollTo(target, anchor: .top) }
		highlighted = target
		Task {
			try? await Task.sleep(for: .seconds(3))
			withAnimation { highlighted = nil }
		}
	}
}

/// Which `claude` executable to run, the defaults for new sessions, the default transcript view, and the session guard.
struct SettingsForm: View {
	let highlighted: SettingsFocus.Target?
	@Setting(ExecutablePathSetting.self) private var executablePath
	@Setting(DefaultModelSetting.self) private var model
	@Setting(PermissionModeSetting.self) private var permissionMode
	@Setting(DefaultTranscriptModeSetting.self) private var transcriptMode
	@State private var isChoosingExecutable = false

	var body: some View {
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
			Section {
				Picker("Default transcript view", selection: $transcriptMode) {
					ForEach(TranscriptMode.allCases) { mode in
						Label(mode.displayName, systemImage: mode.systemImage).tag(mode)
					}
				}
			} header: {
				Text("Transcripts")
			} footer: {
				Text("A session can use its own view, chosen from the toolbar.").foregroundStyle(.secondary)
			}
			#if os(macOS)
				GuardSettingsSection(isHighlighted: highlighted == .sessionGuard)
					.id(SettingsFocus.Target.sessionGuard)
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
