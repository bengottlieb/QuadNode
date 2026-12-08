import Foundation
import QuadModels
import QuadSessions
#if os(macOS)
	import AppKit
#endif

/// Running `git status` for `Workspace+PendingChanges`, and re-reading every working copy when the app becomes active.
extension Workspace {
	/// Each root's state (nil: unknown), at most `pendingChangesReadLimit` git runs at once, each on its own thread.
	nonisolated static func readPendingChanges(_ roots: Set<String>) async -> [String: PendingChanges?] {
		#if os(macOS)
			await withTaskGroup(of: (String, PendingChanges?).self) { group in
				var remaining = roots.makeIterator()
				func readNext() {
					guard let root = remaining.next() else { return }
					group.addTask { (root, await BlockingIO.run { GitWorkingCopy.pendingChanges(at: root) }) }
				}
				for _ in 0..<pendingChangesReadLimit { readNext() }
				var results: [String: PendingChanges?] = [:]
				for await (root, changes) in group {
					results[root] = changes
					readNext()
				}
				return results
			}
		#else
			[:]
		#endif
	}

	/// Re-reads every working copy each time the app becomes active, until the calling task is cancelled.
	public func watchAppActivation() async {
		#if os(macOS)
			for await _ in NotificationCenter.default.notifications(named: NSApplication.didBecomeActiveNotification).map({ _ in () }) {
				refreshPendingChanges()
			}
		#endif
	}
}
