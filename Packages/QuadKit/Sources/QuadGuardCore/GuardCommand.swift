import Foundation
import QuadModels

/// `quadnode-guard <session-start|stop|prompt|session-end>` with the hook JSON on stdin. Returns what to print
/// on stdout: nothing to allow, or `{"decision":"block","reason":…}` to block a prompt. The caller
/// always exits 0, so a failure can never block (exit code 2 would).
public enum GuardCommand {
	public static func run(arguments: [String], input: Data, environment: [String: String], store: GuardStore = GuardStore(directory: GuardStore.standardDirectory), locator: OwnerLocator = OwnerLocator(sessionsDirectory: OwnerLocator.standardSessionsDirectory), now: Date = .now) -> Data? {
		guard arguments.count >= 2, let event = SessionGuard.Event(rawValue: arguments[1]) else { return nil }
		guard let hook = HookInput.decode(input), let sessionId = hook.sessionId else { return nil }
		let engine = GuardEngine(store: store, ownEntrypoint: environment["CLAUDE_CODE_ENTRYPOINT"])
		// The exiting process may no longer be found as the owner; the repair doesn't need it.
		if event == .sessionEnd { engine.sessionEnded(hook); return nil }
		let decision: GuardDecision
		if event == .prompt, let moved = engine.movedDecision(sessionId: sessionId) {
			// A moved session refuses every prompt, whether or not its owner is found.
			decision = moved
		} else {
			guard let pid = locator.owner(sessionId: sessionId, environment: environment) else { return nil }
			decision = engine.handle(event, input: hook, pid: pid, now: now)
		}
		guard case .block(let reason) = decision else { return nil }
		return try? JSONSerialization.data(withJSONObject: ["decision": "block", "reason": reason])
	}
}
