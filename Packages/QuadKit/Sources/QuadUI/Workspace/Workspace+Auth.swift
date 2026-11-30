import Foundation
#if os(macOS)
import QuadDriver
#endif

#if os(macOS)
	extension Workspace {
		/// Asks the CLI whether it's signed in; an unreadable status leaves the banner as it was.
		public func checkAuth() async {
			switch await CLIDriver.authStatus(executableURL: AgentSettings.current.executableURL) {
			case .signedIn: isSignedOut = false
			case .signedOut: isSignedOut = true
			case .unavailable: break
			}
		}

		/// Opens the CLI's sign-in in Terminal, then re-checks until it succeeds (for up to two minutes).
		public func signIn() async {
			do {
				try await CLIDriver.openSignInInTerminal(executableURL: AgentSettings.current.executableURL)
			} catch {
				loadError = "Couldn't start sign-in: \(error.localizedDescription)"
				return
			}
			for _ in 0..<40 where isSignedOut {
				try? await Task.sleep(for: .seconds(3))
				await checkAuth()
			}
		}
	}
#endif
