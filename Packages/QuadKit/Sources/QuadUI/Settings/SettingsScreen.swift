import SwiftUI
import QuadLink
import QuadModels
import SharedSettings

/// App settings (⌘,). Scrolls to and briefly highlights the section another window asked for (`SettingsFocus`).
/// Shows the sharing section when the app passes its `nodeLink`.
public struct SettingsScreen: View {
	let nodeLink: NodeLink?
	@State private var highlighted: SettingsFocus.Target?

	public init(nodeLink: NodeLink? = nil) {
		self.nodeLink = nodeLink
	}

	public var body: some View {
		ScrollViewReader { proxy in
			SettingsForm(highlighted: highlighted, nodeLink: nodeLink)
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

/// Which `claude` executable to run, the defaults for new sessions, the default transcript view, the session guard, and
/// sharing with the user's other Macs.
struct SettingsForm: View {
	let highlighted: SettingsFocus.Target?
	let nodeLink: NodeLink?
	@Setting(ExecutablePathSetting.self) private var executablePath
	@Setting(DefaultModelSetting.self) private var model
	@Setting(PermissionModeSetting.self) private var permissionMode
	@Setting(DefaultTranscriptModeSetting.self) private var transcriptMode
	@Setting(HidesTitleTagsSetting.self) private var hidesTitleTags
	@State private var isChoosingExecutable = false

	var body: some View {
		Form {
			#if os(macOS)
				LaunchAtLoginSection()
			#endif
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
				Text("Sessions")
			} footer: {
				Text("“Follow agent settings” uses the agent’s own permission settings, and a continued session keeps the mode it last ran in. Any other choice overrides them for every session QuadNode starts or continues.").foregroundStyle(.secondary)
			}
			Section {
				Picker("Default transcript view", selection: $transcriptMode) {
					ForEach(TranscriptMode.allCases) { mode in
						Label(mode.displayName, systemImage: mode.systemImage).tag(mode)
					}
				}
				Toggle(isOn: $hidesTitleTags) {
					Text("Hide tags at the start of session titles")
					Text("Shows “[M3S] Fix the login bug” as “Fix the login bug”.")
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
			if let nodeLink {
				NodeSharingSettingsSection(nodeLink: nodeLink)
			}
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
