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
			case .duplicated: throw OpenError.duplicatedProfile(profile.lastPathComponent)
			case .running(let instance):
				try await send(destination.url, to: instance)
			case .stopped:
				try await launch(profile: profile, url: destination.url)
			}
			return true
		}

		/// Starts the profile the way its own launcher does, then finds it by profile directory rather than by PID.
		@MainActor private static func launch(profile: URL, url: URL) async throws {
			let launch = DesktopProfileLaunch(profile: profile, applicationSupport: .applicationSupportDirectory)
			guard let bundleIdentifier = launch.bundleIdentifier else { throw OpenError.unlaunchableProfile }
			guard let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleIdentifier) else {
				if case .keeper(let instance) = launch { throw OpenError.missingKeeperApplication(instance) }
				throw OpenError.missingApplication
			}
			let configuration = NSWorkspace.OpenConfiguration()
			configuration.activates = false
			_ = try await NSWorkspace.shared.openApplication(at: appURL, configuration: configuration)
			let deadline = ContinuousClock.now.advanced(by: .seconds(15))
			while .now < deadline {
				let matching = DesktopAppInstances.running().filter { $0.profileDirectory?.path == profile.path }
				if matching.count == 1, let instance = matching.first {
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
	}
#endif
