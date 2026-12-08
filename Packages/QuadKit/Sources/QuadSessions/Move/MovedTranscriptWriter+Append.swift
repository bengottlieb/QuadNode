import Foundation
import QuadModels

#if os(macOS)
	extension MovedTranscriptWriter {
		/// Appends `part`'s bytes onto `target` (opened `O_APPEND`, never created), only while `target` is still exactly
		/// `existing`: its size and the SHA-256 of those bytes. A write that fails part-way is truncated back to that size,
		/// so the existing bytes stay as they were. `part` is deleted afterwards.
		public static func append(_ part: URL, onto target: URL, expecting existing: SessionMoveCopy) throws {
			let descriptor = open(target.path, O_WRONLY | O_APPEND | O_CLOEXEC)
			guard descriptor >= 0 else { throw errno == ENOENT ? Failure.changed : Failure.couldNotWrite }
			let output = FileHandle(fileDescriptor: descriptor, closeOnDealloc: true)
			defer { try? output.close() }
			var info = stat()
			guard fstat(descriptor, &info) == 0, UInt64(info.st_size) == existing.size else { throw Failure.changed }
			guard (try? TranscriptHash.sha256(of: target, first: existing.size)) == existing.sha256 else { throw Failure.changed }
			do {
				let input = try FileHandle(forReadingFrom: part)
				defer { try? input.close() }
				while let data = try input.read(upToCount: TranscriptHash.chunkSize), !data.isEmpty {
					try output.write(contentsOf: data)
				}
				try output.synchronize()
			} catch {
				_ = ftruncate(descriptor, off_t(existing.size))
				throw Failure.couldNotWrite
			}
			try? FileManager.default.removeItem(at: part)
		}

		/// `<node folder>/Moves`: the receiver's temporary files.
		public static func movesDirectory(in nodeDirectory: URL) -> URL {
			nodeDirectory.appending(path: "Moves", directoryHint: .isDirectory)
		}

		/// Deletes every `*.part` (and nothing else) in `directory`: the temporary files of moves an earlier launch left.
		public static func removeLeftovers(in directory: URL) {
			let files = (try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil)) ?? []
			for file in files where file.pathExtension == "part" {
				try? FileManager.default.removeItem(at: file)
			}
		}
	}
#endif
