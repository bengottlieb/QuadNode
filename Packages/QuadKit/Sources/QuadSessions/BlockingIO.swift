import Foundation

/// Runs synchronous filesystem work that may block indefinitely (a folder-access prompt, a dataless cloud file) on a
/// thread of its own, so a stuck read ties up neither the main actor nor the cooperative thread pool.
public enum BlockingIO {
	public static func run<T: Sendable>(_ work: @escaping @Sendable () -> T) async -> T {
		await withCheckedContinuation { continuation in
			Thread { continuation.resume(returning: work()) }.start()
		}
	}
}
