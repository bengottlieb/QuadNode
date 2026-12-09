import Foundation

/// A dotted version like `1.2.10`, compared component by component as numbers; missing components are 0, so `1.2` equals
/// `1.2.0`. A component that isn't a number counts as 0.
struct AppVersion: Comparable, Sendable {
	let components: [Int]

	init(_ text: String) {
		components = text.trimmingCharacters(in: .whitespaces).split(separator: ".").map { Int($0) ?? 0 }
	}

	static func < (lhs: AppVersion, rhs: AppVersion) -> Bool {
		for index in 0..<max(lhs.components.count, rhs.components.count) {
			let left = lhs.component(index), right = rhs.component(index)
			if left != right { return left < right }
		}
		return false
	}

	static func == (lhs: AppVersion, rhs: AppVersion) -> Bool {
		!(lhs < rhs) && !(rhs < lhs)
	}

	private func component(_ index: Int) -> Int {
		components.indices.contains(index) ? components[index] : 0
	}
}
