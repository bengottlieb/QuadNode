#if os(macOS)
	import AppKit
	import Carbon
	import QuadModels

	public enum DesktopAppOpener {
		/// Empty after delivery. Uncertain ownership returns choices for the caller's profile picker or URL handler.
		@MainActor public static func open(sessionID: String, records: [LiveSessionRecord], index: DesktopAppLink.Index) async throws -> [DesktopAppLink.Destination] {
			let instances = await DesktopAppInstances.snapshot()
			let owners = DesktopAppResolution.owners(sessionID: sessionID, records: records, instances: instances)
			let olderHosts = Set(records.filter { $0.sessionId == sessionID && $0.startedDate == nil && SessionProcessStatus.App(kind: $0.kind, entrypoint: $0.entrypoint) == .desktop }.compactMap(\.hostSessionId))
			switch DesktopAppResolution.resolve(sessionID: sessionID, owners: owners, index: index, unverifiedHosts: olderHosts) {
			case .running(let instance, let url):
				try await send(url, to: instance)
			case .profile(let destination):
				guard try await deliver(destination, instances: instances) else { return [DesktopAppLink.Destination(url: destination.url)] }
			case .choose(let choices):
				guard !choices.isEmpty else { throw OpenError.missingSession }
				return choices
			case .otherAccount(let profile):
				throw DesktopAppLink.OtherAccountError(profile: profile)
			}
			return []
		}

		/// Open a specific saved profile. Starting a stopped profile never gives Launch Services the session URL.
		@MainActor public static func open(_ destination: DesktopAppLink.Destination) async throws {
			let instances = await DesktopAppInstances.snapshot()
			guard try await deliver(destination, instances: instances) else { throw OpenError.unknownProfile }
		}

		@MainActor private static func deliver(_ destination: DesktopAppLink.Destination, instances: [DesktopAppInstances.Instance]) async throws -> Bool {
			guard let profile = destination.profileDirectory?.standardizedFileURL.resolvingSymlinksInPath() else { return false }
			switch DesktopAppInstances.target(profile: profile, instances: instances) {
			case .unknown: return false
			case .running(let instance):
				try await send(destination.url, to: instance)
			case .stopped:
				try await launch(profile: profile, url: destination.url)
			}
			return true
		}

		@MainActor private static func launch(profile: URL, url: URL) async throws {
			guard let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: DesktopAppInstances.bundleIdentifier) else { throw OpenError.missingApplication }
			let configuration = NSWorkspace.OpenConfiguration()
			configuration.createsNewApplicationInstance = true
			configuration.activates = false
			configuration.arguments = ["--user-data-dir=\(profile.path)"]
			configuration.environment = ["CLAUDE_USER_DATA_DIR": profile.path]
			let app = try await NSWorkspace.shared.openApplication(at: appURL, configuration: configuration)
			let deadline = ContinuousClock.now.advanced(by: .seconds(15))
			while .now < deadline, !app.isTerminated {
				if let instance = DesktopAppInstances.instance(app.processIdentifier), let actual = instance.profileDirectory {
					guard actual.path == profile.path else { throw OpenError.unknownProfile }
					try await send(url, to: instance)
					return
				}
				try await Task.sleep(for: .milliseconds(150))
			}
			throw OpenError.unknownProfile
		}

		/// A standard Get URL event addressed to a Unix PID bypasses the system-wide scheme handler.
		@concurrent private static func send(_ url: URL, to instance: DesktopAppInstances.Instance) async throws {
			guard let current = DesktopAppInstances.instance(instance.pid), current.startedAt == instance.startedAt,
				  instance.profileDirectory == nil || current.profileDirectory == instance.profileDirectory else { throw OpenError.changedInstance }
			let event = NSAppleEventDescriptor(eventClass: AEEventClass(kInternetEventClass), eventID: AEEventID(kAEGetURL),
											   targetDescriptor: NSAppleEventDescriptor(processIdentifier: instance.pid),
											   returnID: AEReturnID(kAutoGenerateReturnID), transactionID: AETransactionID(kAnyTransactionID))
			event.setParam(NSAppleEventDescriptor(string: url.absoluteString), forKeyword: AEKeyword(keyDirectObject))
			let reply = try event.sendEvent(options: [.waitForReply, .canInteract], timeout: 10)
			if let error = reply.paramDescriptor(forKeyword: AEKeyword(keyErrorNumber)), error.int32Value != 0 {
				throw NSError(domain: NSOSStatusErrorDomain, code: Int(error.int32Value))
			}
			NSRunningApplication(processIdentifier: instance.pid)?.activate()
		}

		private enum OpenError: LocalizedError {
			case missingSession, unknownProfile, missingApplication, changedInstance

			var errorDescription: String? {
				switch self {
				case .missingSession: "The desktop session could no longer be found."
				case .unknownProfile: "The desktop app’s profile could not be verified."
				case .missingApplication: "The desktop app could not be found."
				case .changedInstance: "The desktop app instance changed before the session could open."
				}
			}
		}
	}
#endif
