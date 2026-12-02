#if os(macOS)
	import Foundation

	/// How a stopped desktop profile may be started. Only the standard profile and Claude Keeper instances have a
	/// launcher that starts them under their own identity; anything else is left for the user to start.
	enum DesktopProfileLaunch: Equatable {
		/// `<Application Support>/Claude`: the stock app with no profile arguments.
		case standard
		/// `<Application Support>/claude-keeper/instances/<name>`: that instance's wrapper app.
		case keeper(instance: String)
		case unsupported

		static let keeperBundlePrefix = "dev.nevyn.ClaudeKeeper.instance."

		init(profile: URL, applicationSupport: URL) {
			let path = Self.components(profile), support = Self.components(applicationSupport)
			guard path.count > support.count, Array(path.prefix(support.count)) == support else { self = .unsupported; return }
			let relative = Array(path.dropFirst(support.count))
			switch relative.count {
			case 1 where relative[0] == "Claude": self = .standard
			case 3 where relative[0] == "claude-keeper" && relative[1] == "instances": self = .keeper(instance: relative[2])
			default: self = .unsupported
			}
		}

		var bundleIdentifier: String? {
			switch self {
			case .standard: DesktopAppInstances.bundleIdentifier
			case .keeper(let instance): Self.keeperBundlePrefix + instance
			case .unsupported: nil
			}
		}

		private static func components(_ url: URL) -> [String] {
			url.standardizedFileURL.resolvingSymlinksInPath().pathComponents.filter { $0 != "/" }
		}
	}
#endif
