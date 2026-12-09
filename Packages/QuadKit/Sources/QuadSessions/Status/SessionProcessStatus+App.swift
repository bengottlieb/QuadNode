import Foundation

public extension SessionProcessStatus {
	/// The app owning the live process.
	enum App: String, Sendable, Hashable {
		case quadNode, desktop, terminal, vscode, sdk, background, unknown

		public var displayName: String {
			switch self {
			case .quadNode: "QuadNode"
			case .desktop: "Desktop app"
			case .terminal: "Terminal"
			case .vscode: "VS Code"
			case .sdk: "SDK"
			case .background: "Background job"
			case .unknown: "Another app"
			}
		}

		/// From the registry's `kind` and `entrypoint` (the CLI's own grouping); QuadNode's hosted sessions are recognised by pid.
		public init(kind: String?, entrypoint: String?) {
			if let kind, kind != "interactive" { self = .background; return }
			switch entrypoint ?? "" {
			case "claude-desktop", "claude-desktop-3p", "local-agent": self = .desktop
			case "claude-vscode": self = .vscode
			case "cli": self = .terminal
			case let value where value.hasPrefix("sdk"): self = .sdk
			default: self = .unknown
			}
		}
	}

	struct Owner: Sendable, Hashable {
		public var app: App
		/// nil for a hosted session whose process hasn't registered yet.
		public var pid: Int32?
		public var version: String?
		public var isRemoteControlled: Bool
		/// The registry's raw `status` and `waitingFor`, and when `status` last changed.
		public var status: String?
		public var waitingFor: String?
		public var statusSince: Date?
		/// The session guard has a record for this session written by this process, so it would refuse a prompt after
		/// another app's turns (a process without one, e.g. started before the guard was installed, isn't protected until
		/// its next prompt); nil when not checked. Set by QuadUI from the guard's state.
		public var isGuarded: Bool?

		public init(app: App, pid: Int32?, version: String? = nil, isRemoteControlled: Bool = false, status: String? = nil, waitingFor: String? = nil, statusSince: Date? = nil, isGuarded: Bool? = nil) {
			self.app = app
			self.pid = pid
			self.version = version
			self.isRemoteControlled = isRemoteControlled
			self.status = status
			self.waitingFor = waitingFor
			self.statusSince = statusSince
			self.isGuarded = isGuarded
		}
	}
}
