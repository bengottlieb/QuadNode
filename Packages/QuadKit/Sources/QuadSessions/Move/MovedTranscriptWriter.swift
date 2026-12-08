import Foundation
import QuadModels

#if os(macOS)
	/// Installs a moved transcript on the receiver (docs/protocol.md §9), the fourth exception to "never write under
	/// `~/.claude`": a new transcript is created exclusively (`renamex_np` with `RENAME_EXCL`; across volumes copied to a
	/// dotted `.<name>.partial` beside it, then the same exclusive rename), and an existing copy only gets the new bytes
	/// appended (`O_APPEND`) after its size and SHA-256 are checked again. Nothing is ever overwritten. Blocks: call
	/// through `BlockingIO`.
	public enum MovedTranscriptWriter {
		/// Why installing failed, in the user's terms (it goes to the owner as the move's abort reason).
		public enum Failure: LocalizedError, Equatable {
			case exists
			case changed
			case couldNotWrite

			public var errorDescription: String? {
				switch self {
				case .exists: "A different copy of this session exists on this Mac."
				case .changed: "This Mac's copy of the session changed while it was moving."
				case .couldNotWrite: "The session couldn't be saved on this Mac."
				}
			}
		}

		/// `rename(from, to)` without replacing anything: 0, or the `errno` it failed with.
		public typealias ExclusiveRename = @Sendable (URL, URL) -> Int32

		public static let exclusiveRename: ExclusiveRename = { from, to in
			renamex_np(from.path, to.path, UInt32(RENAME_EXCL)) == 0 ? 0 : errno
		}

		/// Moves `part` to `target` (creating its folder), never replacing a file there; across volumes (`EXDEV`) it's
		/// copied beside the target first. `part` is gone afterwards unless it failed.
		public static func install(_ part: URL, at target: URL, rename: ExclusiveRename = exclusiveRename) throws {
			let folder = target.deletingLastPathComponent()
			do {
				try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
			} catch {
				throw Failure.couldNotWrite
			}
			switch rename(part, target) {
			case 0: return
			case EEXIST: throw Failure.exists
			case EXDEV: try installAcrossVolumes(part, at: target, rename: rename)
			default: throw Failure.couldNotWrite
			}
		}

		private static func installAcrossVolumes(_ part: URL, at target: URL, rename: ExclusiveRename) throws {
			let staging = target.deletingLastPathComponent().appending(path: ".\(target.deletingPathExtension().lastPathComponent).partial")
			try copyExclusively(part, to: staging)
			switch rename(staging, target) {
			case 0:
				try? FileManager.default.removeItem(at: part)
			case let failure:
				try? FileManager.default.removeItem(at: staging)
				throw failure == EEXIST ? Failure.exists : Failure.couldNotWrite
			}
		}

		/// Copies into a new file (`O_EXCL`) and flushes it; a failure removes what it created.
		private static func copyExclusively(_ source: URL, to destination: URL) throws {
			let descriptor = open(destination.path, O_WRONLY | O_CREAT | O_EXCL | O_CLOEXEC, 0o600)
			guard descriptor >= 0 else { throw errno == EEXIST ? Failure.exists : Failure.couldNotWrite }
			let output = FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
			do {
				let input = try FileHandle(forReadingFrom: source)
				defer { try? input.close() }
				while let data = try input.read(upToCount: TranscriptHash.chunkSize), !data.isEmpty {
					try output.write(contentsOf: data)
				}
				try output.synchronize()
				try output.close()
			} catch {
				try? output.close()
				try? FileManager.default.removeItem(at: destination)
				throw Failure.couldNotWrite
			}
		}
	}
#endif
