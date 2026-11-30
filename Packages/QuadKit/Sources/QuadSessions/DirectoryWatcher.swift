import Foundation

#if os(macOS)
	import CoreServices

	/// FSEvents wrapped in an `AsyncStream`. FSEvents coalesces events for `latency` seconds after the first
	/// one, which is the debounce. The stream (not Sendable) is only touched on `queue`, the queue FSEvents
	/// calls back on; that is what makes the `@unchecked Sendable` sound.
	final class DirectoryWatcher: @unchecked Sendable {
		private let queue = DispatchQueue(label: "QuadSessions.DirectoryWatcher")
		private let continuation: AsyncStream<Void>.Continuation
		private let isRelevant: @Sendable (String) -> Bool
		private var stream: FSEventStreamRef?

		static func changes(in directories: [URL], latency: TimeInterval = 0.5, isRelevant: @escaping @Sendable (String) -> Bool) -> AsyncStream<Void> {
			AsyncStream(bufferingPolicy: .bufferingNewest(1)) { continuation in
				let watcher = DirectoryWatcher(continuation: continuation, isRelevant: isRelevant)
				watcher.queue.async { watcher.start(directories.map(\.path), latency: latency) }
				continuation.onTermination = { _ in watcher.queue.async { watcher.stop() } }
			}
		}

		private init(continuation: AsyncStream<Void>.Continuation, isRelevant: @escaping @Sendable (String) -> Bool) {
			self.continuation = continuation
			self.isRelevant = isRelevant
		}

		private func start(_ paths: [String], latency: TimeInterval) {
			var context = FSEventStreamContext(version: 0, info: Unmanaged.passUnretained(self).toOpaque(), retain: nil, release: nil, copyDescription: nil)
			let callback: FSEventStreamCallback = { _, info, _, paths, _, _ in
				guard let info else { return }
				let watcher = Unmanaged<DirectoryWatcher>.fromOpaque(info).takeUnretainedValue()
				let changed = unsafeBitCast(paths, to: NSArray.self).compactMap { $0 as? String }
				if changed.contains(where: watcher.isRelevant) { watcher.continuation.yield() }
			}
			let flags = FSEventStreamCreateFlags(kFSEventStreamCreateFlagUseCFTypes | kFSEventStreamCreateFlagFileEvents)
			guard let stream = FSEventStreamCreate(nil, callback, &context, paths as CFArray, FSEventStreamEventId(kFSEventStreamEventIdSinceNow), latency, flags) else { return }
			FSEventStreamSetDispatchQueue(stream, queue)
			FSEventStreamStart(stream)
			self.stream = stream
		}

		/// After invalidation no more callbacks arrive; the termination handler keeps `self` alive until here.
		private func stop() {
			guard let stream else { return }
			FSEventStreamStop(stream)
			FSEventStreamInvalidate(stream)
			FSEventStreamRelease(stream)
			self.stream = nil
		}
	}
#endif
