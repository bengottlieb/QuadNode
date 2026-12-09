import Foundation
import QuadModels

extension NodeLoad {
	/// One short line for a Mac's load: "CPU 40 % · 9 GB free" (memory in whole GiB, as macOS counts GB).
	func statusText() -> String {
		"CPU \(cpuPercent) % · \(availableMemoryBytes / NodeLoad.memoryStep) GB free"
	}
}
