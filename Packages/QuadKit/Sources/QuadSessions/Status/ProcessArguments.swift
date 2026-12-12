import Foundation

/// A process's argv as `sysctl(KERN_PROCARGS2)` returns it; the parse is plain bytes so it's testable everywhere.
enum ProcessArguments {
	/// The bytes are argc (a native `Int32`), the executable path, NUL padding, then argc NUL-terminated arguments (the
	/// environment follows; it's never read). Anything malformed yields what was read so far.
	static func parse(_ bytes: [UInt8]) -> [String] {
		let countSize = MemoryLayout<Int32>.size
		guard bytes.count > countSize else { return [] }
		let argc = Int(bytes.withUnsafeBytes { $0.loadUnaligned(as: Int32.self) })
		var index = countSize
		while index < bytes.count, bytes[index] != 0 { index += 1 }
		while index < bytes.count, bytes[index] == 0 { index += 1 }
		var arguments: [String] = []
		while arguments.count < argc, index < bytes.count {
			let end = bytes[index...].firstIndex(of: 0) ?? bytes.endIndex
			arguments.append(String(decoding: bytes[index..<end], as: UTF8.self))
			index = end + 1
		}
		return arguments
	}
}
