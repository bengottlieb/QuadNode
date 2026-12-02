#if os(macOS)
	import Foundation
	import QuadModels

	enum DesktopAppResolution: Equatable, Sendable {
		typealias Destination = DesktopAppLink.Destination
		typealias Instance = DesktopAppInstances.Instance

		case running(Instance, URL)
		case profile(Destination)
		case choose([Destination])
		/// Only records filed under an account the profile isn't signed in to.
		case otherAccount(URL)

		struct Owner: Hashable, Sendable {
			var instance: Instance?
			var hostID: String?
		}

		static func owners(sessionID: String, records: [LiveSessionRecord], instances: [Instance]) -> Set<Owner> {
			let byPID = Dictionary(uniqueKeysWithValues: instances.map { ($0.pid, $0) })
			return Set(records.compactMap { record in
				guard record.sessionId == sessionID, SessionProcessStatus.App(kind: record.kind, entrypoint: record.entrypoint) == .desktop,
					  let start = record.startedDate, let cliStart = ProcessInspector.sample(record.pid)?.startedAt, cliStart <= start,
					  ProcessInspector.isProcess(record.pid, startedAround: start),
					  DesktopAppInstances.executablePath(record.pid).map({ URL(filePath: $0).lastPathComponent.lowercased() }) == "claude" else { return nil }
				let instance = ancestor(of: record.pid, instances: byPID)
				let host = record.hostSessionId.flatMap { DesktopAppLink.isLocalId($0) ? $0 : nil }
				return instance == nil && host == nil ? nil : Owner(instance: instance, hostID: host)
			})
		}

		private static func ancestor(of cli: Int32, instances: [Int32: Instance]) -> Instance? {
			var pid = cli
			var visited: Set<Int32> = []
			while pid > 1, visited.insert(pid).inserted, let sample = ProcessInspector.sample(pid) {
				if let instance = instances[pid], sample.startedAt == instance.startedAt { return instance }
				pid = sample.parentPid
			}
			return nil
		}

		static func resolve(sessionID: String, owners: Set<Owner>, index: DesktopAppLink.Index, unverifiedHosts: Set<String> = []) -> Self {
			if owners.isEmpty {
				let destinations = DesktopAppLink.destinations(cliSessionId: sessionID, index: index)
				if !destinations.isEmpty { return saved(destinations) }
				if let profile = DesktopAppLink.otherAccountProfile(cliSessionId: sessionID, index: index) { return .otherAccount(profile) }
				let links = unverifiedHosts.sorted().compactMap { DesktopAppLink.url(hostSessionId: $0) }
				return .choose(links.map { Destination(url: $0) })
			}
			// An actual desktop ancestor identifies the process. Host IDs alone only identify a link.
			let instances = Set(owners.compactMap(\.instance))
			var choices: Set<Destination> = []
			for instance in instances {
				let hosts = Set(owners.filter { $0.instance == instance }.compactMap(\.hostID))
				if hosts.isEmpty, let profile = instance.profileDirectory {
					choices.formUnion(DesktopAppLink.destinations(cliSessionId: sessionID, profileDirectory: profile, index: index))
				}
				for host in hosts {
					choices.formUnion(DesktopAppLink.destinations(cliSessionId: sessionID, hostSessionId: host, profileDirectory: instance.profileDirectory, index: index))
				}
			}
			if instances.isEmpty {
				for host in Set(owners.compactMap(\.hostID)) {
					choices.formUnion(DesktopAppLink.destinations(cliSessionId: sessionID, hostSessionId: host, index: index))
				}
				if choices.count == 1 { return saved(Array(choices)) }
			}
			if instances.count == 1, let instance = instances.first, choices.count == 1, let destination = choices.first {
				return .running(instance, destination.url)
			}
			// A verified live process without a matching local ID cannot automatically open a link from a different profile.
			if choices.isEmpty { choices.formUnion(DesktopAppLink.destinations(cliSessionId: sessionID, index: index)) }
			if let first = choices.first, choices.allSatisfy({ $0.url == first.url }) {
				return .choose([Destination(url: first.url)])
			}
			return .choose(choices.sorted {
				($0.profileDirectory?.path ?? "", $0.url.absoluteString) < ($1.profileDirectory?.path ?? "", $1.url.absoluteString)
			})
		}

		private static func saved(_ destinations: [Destination]) -> Self {
			if destinations.count == 1, let destination = destinations.first, destination.profileDirectory != nil {
				return .profile(destination)
			}
			return .choose(destinations)
		}
	}
#endif
