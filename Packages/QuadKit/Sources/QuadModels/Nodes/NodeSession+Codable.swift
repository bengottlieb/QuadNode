import Foundation

extension NodeSession: Codable {
	private enum CodingKeys: String, CodingKey {
		case id, rawID, provider, title, lastPrompt, modified, gitBranch, costUSD, pendingAsk, isAutomation, cwd, project, parentID
		case phase, waitingReason, turnStartedAt, lastActivityAt, model, contextTokens, activity, subagentCount, backgroundTaskCount, ownerApp, movedTo
	}

	/// Tolerant: `id`, `modified` and `project` are required; anything else missing or mistyped takes its default, and
	/// unknown `provider`/`phase`/`ownerApp` strings are kept as they are.
	public init(from decoder: Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		func value<T: Decodable>(_ key: CodingKeys) -> T? { try? container.decode(T.self, forKey: key) }
		id = try container.decode(String.self, forKey: .id)
		modified = try container.decode(Date.self, forKey: .modified)
		project = try container.decode(String.self, forKey: .project)
		rawID = value(.rawID) ?? id
		provider = value(.provider) ?? "claude"
		title = value(.title)
		lastPrompt = value(.lastPrompt)
		gitBranch = value(.gitBranch)
		costUSD = value(.costUSD)
		pendingAsk = value(.pendingAsk)
		isAutomation = value(.isAutomation) ?? false
		cwd = value(.cwd)
		parentID = value(.parentID)
		phase = value(.phase) ?? "inactive"
		waitingReason = value(.waitingReason)
		turnStartedAt = value(.turnStartedAt)
		lastActivityAt = value(.lastActivityAt)
		model = value(.model)
		contextTokens = value(.contextTokens)
		activity = value(.activity)
		subagentCount = value(.subagentCount) ?? 0
		backgroundTaskCount = value(.backgroundTaskCount) ?? 0
		ownerApp = value(.ownerApp)
		movedTo = value(.movedTo)
	}

	/// Written by hand (synthesis can't reach across files); nil fields are left out.
	public func encode(to encoder: Encoder) throws {
		var container = encoder.container(keyedBy: CodingKeys.self)
		try container.encode(id, forKey: .id)
		try container.encode(rawID, forKey: .rawID)
		try container.encode(provider, forKey: .provider)
		try container.encodeIfPresent(title, forKey: .title)
		try container.encodeIfPresent(lastPrompt, forKey: .lastPrompt)
		try container.encode(modified, forKey: .modified)
		try container.encodeIfPresent(gitBranch, forKey: .gitBranch)
		try container.encodeIfPresent(costUSD, forKey: .costUSD)
		try container.encodeIfPresent(pendingAsk, forKey: .pendingAsk)
		try container.encode(isAutomation, forKey: .isAutomation)
		try container.encodeIfPresent(cwd, forKey: .cwd)
		try container.encode(project, forKey: .project)
		try container.encodeIfPresent(parentID, forKey: .parentID)
		try container.encode(phase, forKey: .phase)
		try container.encodeIfPresent(waitingReason, forKey: .waitingReason)
		try container.encodeIfPresent(turnStartedAt, forKey: .turnStartedAt)
		try container.encodeIfPresent(lastActivityAt, forKey: .lastActivityAt)
		try container.encodeIfPresent(model, forKey: .model)
		try container.encodeIfPresent(contextTokens, forKey: .contextTokens)
		try container.encodeIfPresent(activity, forKey: .activity)
		try container.encode(subagentCount, forKey: .subagentCount)
		try container.encode(backgroundTaskCount, forKey: .backgroundTaskCount)
		try container.encodeIfPresent(ownerApp, forKey: .ownerApp)
		try container.encodeIfPresent(movedTo, forKey: .movedTo)
	}
}
