import Foundation
import QuadModels

#if os(macOS)
	/// Shares one initialized connection across list refreshes and concurrently opened transcripts.
	actor CodexHistoryTransport {
		private let executable: URL?
		private let environment: [String: String]
		private var connection: Task<CodexRPCConnection, any Error>?
		private var generation = 0

		init(executable: URL? = nil, environment: [String: String] = ProcessInfo.processInfo.environment) {
			self.executable = executable
			self.environment = environment
		}

		func request(_ method: String, _ params: [String: JSONValue]) async throws -> JSONValue {
			try Task.checkCancellation()
			if connection == nil {
				generation += 1
				connection = Task { try await open() }
			}
			let current = generation
			let service: CodexRPCConnection
			do {
				service = try await connection!.value
			} catch {
				if current == generation { connection = nil }
				throw error
			}
			do {
				return try await service.request(method, params)
			} catch {
				if await service.closed, current == generation { connection = nil }
				throw error
			}
		}

		private func open() async throws -> CodexRPCConnection {
			guard let path = executable ?? CodexExecutable.locate() else { throw CodexHistoryError.missingExecutable }
			// The proxy attaches to a running daemon; without one it exits immediately.
			for arguments in [["app-server", "proxy"], ["app-server"]] {
				let service = try CodexRPCConnection(executable: path, arguments: arguments, environment: environment)
				await service.startReading()
				do {
					let info: JSONValue = .object(["name": .string("quadnode"), "title": .string("QuadNode"), "version": .string("1")])
					_ = try await service.request("initialize", ["clientInfo": info, "capabilities": .object(["experimentalApi": .bool(true)])])
					try await service.notifyInitialized()
					return service
				} catch {
					await service.close()
					if arguments.count == 1 { throw error }
				}
			}
			throw CodexHistoryError.disconnected
		}
	}
#endif
