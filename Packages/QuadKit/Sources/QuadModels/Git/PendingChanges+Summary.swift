import Foundation

extension PendingChanges {
	/// "Uncommitted changes", "3 unpushed commits", or both; nil when nothing is pending.
	public var summary: String? {
		let unpushed = unpushedCount == 1 ? "1 unpushed commit" : "\(unpushedCount) unpushed commits"
		switch (hasUncommitted, unpushedCount > 0) {
		case (true, true): return "Uncommitted changes and \(unpushed)"
		case (true, false): return "Uncommitted changes"
		case (false, true): return unpushed.prefix(1).uppercased() + unpushed.dropFirst()
		case (false, false): return nil
		}
	}
}
