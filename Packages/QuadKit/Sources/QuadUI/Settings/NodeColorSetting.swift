import SwiftUI
import QuadLink
import QuadModels
import SharedSettings

/// "This Mac’s color": a `NodeColor` name the user's other Macs draw this Mac's session labels in; "" (the default) for
/// none. Set it from the command line with `-nodes.color orange`.
struct NodeColorSetting: SettingsKey {
	static let defaultValue = ""
	static var name: String { "nodes.color" }
}

extension NodeLink {
	/// Stamps the chosen colour into what this node publishes (at launch, and when the picker changes).
	func applyColorSetting() {
		let color = NodeColor(rawValue: NodeColorSetting.sharedValue)
		if self.color != color { self.color = color }
	}
}

extension NodeColor {
	/// The system colour of that name.
	var color: Color {
		switch self {
		case .red: .red
		case .orange: .orange
		case .yellow: .yellow
		case .green: .green
		case .mint: .mint
		case .teal: .teal
		case .cyan: .cyan
		case .blue: .blue
		case .indigo: .indigo
		case .purple: .purple
		case .pink: .pink
		case .brown: .brown
		}
	}
}

/// Picks this Mac's colour: Default (none) or one of the palette, each with its swatch.
struct NodeColorPicker: View {
	@Binding var selection: String

	var body: some View {
		Picker("This Mac’s color", selection: $selection) {
			Text("Default").tag("")
			ForEach(NodeColor.allCases) { color in
				Label {
					Text(color.displayName)
				} icon: {
					Image(systemName: "circle.fill")
						.symbolRenderingMode(.palette)
						.foregroundStyle(color.color)
				}
				.tag(color.rawValue)
			}
		}
	}
}
