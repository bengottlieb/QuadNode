import Foundation

public extension SessionProcessStatus {
	/// The session's last turn ended on a usage limit: the newest API error is a rate limit the CLI isn't retrying (its
	/// synthetic "limit reached" reply), nothing has answered since (a real response or a new prompt clears `apiError`),
	/// and its reset time, when known, hasn't passed. It doesn't change the phase: a session stopped by a limit is
	/// usually idle (Paused on the board), never needs-you.
	struct UsageLimit: Sendable, Hashable {
		public var since: Date?
		public var resetsAt: Date?

		public init(since: Date? = nil, resetsAt: Date? = nil) {
			self.since = since
			self.resetsAt = resetsAt
		}
	}

	func usageLimit(now: Date = .now) -> UsageLimit? {
		guard let error = apiError, error.isRateLimit, error.retryAttempt == nil else { return nil }
		if let resetsAt = error.resetsAt, resetsAt <= now { return nil }
		return UsageLimit(since: error.at, resetsAt: error.resetsAt)
	}
}
