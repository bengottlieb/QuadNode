import Foundation
import QuadModels

#if DEBUG
	/// Replays fixture stream-json instead of running the CLI: a prompt plays the turn up to its
	/// permission requests; allowing the Write plays the rest.
	actor DemoBackend: SessionBackend {
		nonisolated let messages: AsyncStream<StreamMessage>
		private let continuation: AsyncStream<StreamMessage>.Continuation
		private let phaseOne = DemoFixtures.messages(DemoFixtures.turnUntilApproval)
		private let phaseTwo = DemoFixtures.messages(DemoFixtures.turnAfterApproval)
		private var hasPlayedPhaseTwo = false

		init() {
			(messages, continuation) = AsyncStream.makeStream(of: StreamMessage.self)
		}

		func start() async throws {}

		func interrupt() async throws {}

		func exitProblem() async -> String? { nil }

		func send(_ message: StdinMessage) async throws {
			switch message {
			case .userText:
				await play(phaseOne)
			case .permissionResponse(_, .allow) where !hasPlayedPhaseTwo:
				hasPlayedPhaseTwo = true
				await play(phaseTwo)
			default:
				break
			}
		}

		func shutdown() async {
			continuation.finish()
		}

		private func play(_ lines: [StreamMessage]) async {
			for line in lines {
				try? await Task.sleep(for: .milliseconds(40))
				continuation.yield(line)
			}
		}
	}

	extension DemoFixtures {
		static func messages(_ jsonl: String) -> [StreamMessage] {
			jsonl.split(separator: "\n").compactMap { try? JSONLines.decode(StreamMessage.self, from: String($0)) }
		}

		static func entries(_ jsonl: String) -> [TranscriptEntry] {
			jsonl.split(separator: "\n").compactMap { try? JSONLines.decode(TranscriptEntry.self, from: String($0)) }
		}

		static let prompt = "Create hello.txt here containing hi"
	}
#endif
