import Foundation
import QuadModels

#if os(macOS)
	/// Result of `claude auth status --json`.
	public enum AuthStatus: Sendable, Hashable {
		/// `details` is the CLI's JSON: `loggedIn`, `authMethod` (e.g. `claude.ai`), `apiProvider`, ...
		case signedIn(details: JSONValue)
		case signedOut(details: JSONValue)
		/// The CLI couldn't be found or its output couldn't be read.
		case unavailable(reason: String)

		public var isSignedIn: Bool {
			if case .signedIn = self { return true }
			return false
		}
	}

	extension CLIDriver {
		/// Runs `claude auth status --json` with the same scrubbed environment the driver uses, so the answer
		/// reflects the user's own `claude auth login` rather than an inherited API key.
		public static func authStatus(executableURL: URL? = nil) async -> AuthStatus {
			guard let executable = await CLILocator.locate(configured: executableURL) else { return .unavailable(reason: "The claude CLI wasn't found.") }
			do {
				let output = try await ProcessOutput.run(executable, arguments: ["auth", "status", "--json"], environment: await CLIEnvironment.forLaunching(executable))
				let details = try JSONLines.decode(JSONValue.self, from: output.stdout)
				return details["loggedIn"]?.boolValue == true ? .signedIn(details: details) : .signedOut(details: details)
			} catch {
				return .unavailable(reason: "Couldn't read `claude auth status`: \(error.localizedDescription)")
			}
		}
	}
#endif
