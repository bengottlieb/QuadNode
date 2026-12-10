import SwiftUI
import QuadSessions

/// "Usage limit · resets 3:00 PM" with the hourglass the inspector uses for rate limits, while the session's last turn
/// ended on a usage limit (`SessionProcessStatus.usageLimit(now:)`); nothing otherwise. `isCompact` (sidebar rows): the
/// hourglass and the reset time only, or the hourglass alone, with the full text as tooltip. Re-checked every minute, so
/// it goes away once the reset time passes.
struct UsageLimitLabel: View {
	let status: SessionProcessStatus
	var isCompact = false

	var body: some View {
		if status.apiError?.isRateLimit == true {
			TimelineView(.everyMinute) { context in
				if let limit = status.usageLimit(now: context.date) {
					UsageLimitLabelContent(limit: limit, isCompact: isCompact, now: context.date)
						.foregroundStyle(.failure)
						.lineLimit(1)
						.help(isCompact ? StatusText.usageLimit(limit, now: context.date) : status.apiError?.message ?? "")
				}
			}
		}
	}
}

struct UsageLimitLabelContent: View {
	let limit: SessionProcessStatus.UsageLimit
	let isCompact: Bool
	let now: Date

	var body: some View {
		let full = StatusText.usageLimit(limit, now: now)
		if isCompact {
			// Not a `Label`: a sidebar list tints a label's icon with the accent colour. Kept whole, so the reset time
			// doesn't truncate before the row's other parts do.
			HStack {
				Image(systemName: "hourglass")
				if let resetsAt = limit.resetsAt { Text(StatusText.usageLimitReset(resetsAt, now: now)) }
			}
			.fixedSize()
			.accessibilityElement(children: .ignore)
			.accessibilityLabel(full)
		} else {
			Label(full, systemImage: "hourglass")
		}
	}
}
