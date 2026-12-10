import Foundation
import SharedSettings

/// Whether the status board shows the Done lane in full; off (the default) it's a narrow strip that still takes drops
/// and expands when clicked. Set from the board: clicking the strip, or the expanded lane's header.
struct BoardShowsDoneLaneSetting: SettingsKey {
	static let defaultValue = false
	static var name: String { "board.showsDoneLane" }
}
