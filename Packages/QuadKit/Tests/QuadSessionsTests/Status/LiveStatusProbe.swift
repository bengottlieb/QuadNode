import Foundation
import Testing
import QuadModels
@testable import QuadSessions

/// Read-only probe of this Mac's live sessions: `QUADNODE_STATUS_PROBE=1 swift test --filter LiveStatusProbe`.
/// Prints phases and counts only (no titles or content).
struct LiveStatusProbe {
	@Test(.enabled(if: ProcessInfo.processInfo.environment["QUADNODE_STATUS_PROBE"] == "1"))
	func printLiveStatuses() async throws {
		let store = LocalSessionStore()
		let sessions = try await store.sessions()
		let monitor = SessionStatusMonitor(sessionsDirectory: store.liveSessionsDirectory)
		_ = await monitor.statuses(for: sessions)
		try await Task.sleep(for: .seconds(1.5))
		let statuses = await monitor.statuses(for: sessions)
		for (id, status) in statuses.sorted(by: { $0.key < $1.key }) {
			let owner = status.owner ?? status.staleOwner
			let tools: [String] = switch status.current {
			case .tools(let tools): tools.map(\.name)
			case .some(let other): ["\(other)".components(separatedBy: "(").first ?? ""]
			case nil: []
			}
			let commands = status.runningCommands.map(\.displayName)
			let servers = status.processes.filter { $0.kind == .server }.count
			print("STATUS \(id.prefix(8)) phase=\(status.phase.rawValue) app=\(owner?.app.rawValue ?? "-") reg=\(owner?.status ?? "-")/\(owner?.waitingFor ?? "-") rc=\(owner?.isRemoteControlled ?? false) current=\(tools) subagents=\(status.subagents.count) bg=\(status.backgroundTasks.count) commands=\(commands) servers=\(servers) cpu=\(status.cpuPercent.map { String(format: "%.1f", $0) } ?? "-") ctx=\(status.contextTokens ?? 0) takeOver=\(status.canTakeOver)")
		}
		print("STATUS total sessions=\(sessions.count) withOwnerRecord=\(statuses.count)")
	}
}
