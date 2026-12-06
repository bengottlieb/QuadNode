@testable import QuadUI
import SwiftUI
import Testing

struct ConstellationPaletteTests {
	static let cases: [(Color, UInt32)] = [
		(ConstellationPalette.background, 0x26215C),
		(ConstellationPalette.workingBackground, 0xDCD8FA),
		(ConstellationPalette.edge, 0x534AB7),
		(ConstellationPalette.idle, 0xAFA9EC),
		(ConstellationPalette.working, 0x378ADD),
	]

	@Test(arguments: cases.indices)
	func paletteMatchesHex(index: Int) {
		let (color, hex) = Self.cases[index]
		let channel = { (shift: UInt32) in Double((hex >> shift) & 0xFF) / 255 }
		let expected = Color(.sRGB, red: channel(16), green: channel(8), blue: channel(0)).resolve(in: EnvironmentValues())
		let actual = color.resolve(in: EnvironmentValues())
		#expect(abs(actual.red - expected.red) < 0.002, "red of \(String(hex, radix: 16))")
		#expect(abs(actual.green - expected.green) < 0.002, "green of \(String(hex, radix: 16))")
		#expect(abs(actual.blue - expected.blue) < 0.002, "blue of \(String(hex, radix: 16))")
	}
}
