import Foundation

extension String {
	/// The string without ANSI escape sequences (colors, cursor moves) that the CLI embeds in some reasons.
	public var strippingANSI: String {
		replacing(/\u{1B}\[[0-9;?]*[ -\/]*[@-~]/, with: "").replacing(/\u{1B}\][^\u{07}]*\u{07}/, with: "")
	}
}
