import Foundation

#if os(macOS)
	extension CodexRPCConnection {
		func startReading() {
			let (chunks, signal) = AsyncStream.makeStream(of: Data.self)
			output.readabilityHandler = { handle in
				let data = handle.availableData
				if data.isEmpty {
					handle.readabilityHandler = nil
					signal.finish()
				} else { signal.yield(data) }
			}
			// Process stdout is newline-delimited JSON. Unicode line separators inside strings are data.
			Task { [weak self] in
				var line = Data()
				for await chunk in chunks {
					var start = chunk.startIndex
					while let end = chunk[start...].firstIndex(of: 0x0a) {
						line.append(chunk[start..<end])
						if !line.isEmpty { await self?.receive(line) }
						line.removeAll(keepingCapacity: true)
						start = chunk.index(after: end)
					}
					line.append(chunk[start...])
				}
				await self?.close()
			}
		}
	}
#endif
