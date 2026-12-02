#if os(macOS)
	import Foundation

	extension DesktopAppOpener {
		enum OpenError: LocalizedError {
			case missingSession, unknownProfile, missingApplication, unlaunchableProfile, missingKeeperApplication(String), changedInstance, duplicatedProfile(String)

			var errorDescription: String? {
				switch self {
				case .missingSession: "The desktop session could no longer be found."
				case .unknownProfile: "The desktop app’s profile could not be verified."
				case .unlaunchableProfile: "This desktop app instance isn’t running and QuadNode can’t start it. Start that instance yourself, then try again."
				case .missingApplication: "The desktop app could not be found."
				case .missingKeeperApplication(let instance): "The app for the Claude Keeper instance “\(instance)” could not be found."
				case .changedInstance: "The desktop app instance changed before the session could open."
				case .duplicatedProfile(let profile): "Two copies of the desktop app are running on the “\(profile)” profile, so QuadNode can’t tell which one should open this session. Quit the extra copy, then try again."
				}
			}
		}
	}
#endif
