import Foundation

extension Collection where Element == Data {
	/// The lines joined by newlines, with none after the last (`terminated` adds one), in one buffer. The generic
	/// `joined(separator:)` goes byte by byte, which in an unoptimized build took seconds for a few MB of transcript.
	public func joinedLines(terminated: Bool = false) -> Data {
		var data = Data(capacity: reduce(count) { $0 + $1.count })
		for (index, line) in enumerated() {
			if index > 0 { data.append(UInt8(ascii: "\n")) }
			data.append(line)
		}
		if terminated, !isEmpty { data.append(UInt8(ascii: "\n")) }
		return data
	}
}
