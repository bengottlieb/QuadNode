import Foundation
import QuadModels

/// User content that isn't a typed prompt (`TranscriptEvent`).
extension TranscriptFold {
	/// A command's output in an entry of its own goes into the command's row when that row has none yet.
	mutating func append(event: TranscriptEvent, id: String, isSidechain: Bool, date: Date?) {
		if event.kind == .output, let last = items.indices.last, case .event(var command) = items[last].kind,
		   command.kind == .command || command.kind == .shell, command.detail.isEmpty {
			command.detail = event.detail
			items[last].kind = .event(command)
			return
		}
		append(.event(event), id: id, isSidechain: isSidechain, date: date)
	}
}
