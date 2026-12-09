import SwiftUI
import QuadSessions

struct SubagentRow: View {
	let agent: SessionProcessStatus.SubagentActivity
	let now: Date

	var body: some View {
		VStack(alignment: .leading) {
			Text(agent.description ?? "Subagent")
				.font(.headline)
			Text(StatusText.joined(agent.agentType, agent.isBackground ? "background" : nil, agent.startedAt.map { "running \(StatusText.elapsed(now.timeIntervalSince($0)))" }))
				.foregroundStyle(.secondary)
			if let tool = agent.tools.first {
				Label(StatusText.toolLine(tool), systemImage: "hammer")
					.lineLimit(2)
			}
			if let last = agent.lastActivityAt {
				Text("Last activity \(.currentDate, format: RelativeTimeText.style(last, presentation: .numeric, unitsStyle: .abbreviated))")
					.foregroundStyle(.secondary)
			}
		}
		.font(.callout)
	}
}

/// `run_in_background` shells and agents that haven't reported back.
struct BackgroundTasksSection: View {
	let tasks: [SessionProcessStatus.BackgroundTask]
	let now: Date

	var body: some View {
		if !tasks.isEmpty {
			Section("Background Tasks") {
				ForEach(tasks) { task in
					LabeledContent {
						if let start = task.startedAt {
							Text(StatusText.elapsed(now.timeIntervalSince(start)))
								.monospacedDigit()
						}
					} label: {
						Label(task.summary ?? task.id, systemImage: task.kind == .shell ? "terminal" : "person.2")
					}
				}
			}
		}
	}
}

/// The owner's child processes: tool commands running now, then long-lived servers; CPU of the owner itself.
struct ProcessesSection: View {
	let status: SessionProcessStatus
	let now: Date

	var body: some View {
		let servers = status.processes.filter { $0.kind == .server }
		if !status.processes.isEmpty || status.cpuPercent != nil {
			Section("Processes") {
				if let cpu = status.cpuPercent {
					LabeledContent("CPU", value: (cpu / 100).formatted(.percent.precision(.fractionLength(0))))
				}
				ForEach(status.runningCommands) { command in
					LabeledContent {
						if let start = command.startedAt {
							Text(StatusText.elapsed(now.timeIntervalSince(start)))
								.monospacedDigit()
						}
					} label: {
						Label(command.displayName, systemImage: "terminal")
					}
				}
				if !servers.isEmpty {
					LabeledContent("Servers", value: servers.map(\.displayName).joined(separator: ", "))
				}
			}
		}
	}
}

/// Model, context in use, last compaction and cost.
struct UsageSection: View {
	let status: SessionProcessStatus

	var body: some View {
		if status.model != nil || status.contextTokens != nil || status.costUSD != nil || status.lastCompactionAt != nil {
			Section("Usage") {
				if let model = status.model { LabeledContent("Model", value: model) }
				if let tokens = status.contextTokens {
					LabeledContent("Context", value: "\(tokens.formatted(.number.notation(.compactName))) tokens")
				}
				if let compaction = status.lastCompactionAt {
					LabeledContent("Last compaction") { RelativeTimeText(date: compaction) }
				}
				if let cost = status.costUSD { LabeledContent("Cost", value: cost, format: .currency(code: "USD")) }
			}
		}
	}
}

/// An API error the CLI is retrying (or gave up on); a usage limit the last turn ended on, with its reset time when known.
struct APIErrorSection: View {
	let error: SessionProcessStatus.APIErrorState?
	let usageLimit: SessionProcessStatus.UsageLimit?
	let now: Date

	var body: some View {
		if let error {
			Section(usageLimit == nil ? "API Error" : "Usage Limit") {
				Label(error.message, systemImage: error.isRateLimit ? "hourglass" : "exclamationmark.icloud")
					.foregroundStyle(.red)
				if let resetsAt = usageLimit?.resetsAt {
					LabeledContent("Resets") { Text(StatusText.usageLimitReset(resetsAt, now: now)) }
				}
				if let attempt = error.retryAttempt {
					LabeledContent("Retry", value: error.maxRetries.map { "\(attempt) of \($0)" } ?? String(attempt))
				}
				if let at = error.at { LabeledContent("Reported") { RelativeTimeText(date: at) } }
			}
		}
	}
}
