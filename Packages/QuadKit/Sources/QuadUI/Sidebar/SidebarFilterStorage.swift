import Foundation
import QuadSessions

/// The part of the sidebar filter that survives relaunches (collection and tags, not the search text), as one JSON
/// string for `@SceneStorage`. Decoding is tolerant: garbage or an unknown collection yields what it can, never a throw.
struct SidebarFilterStorage: Equatable, Codable {
	var collection: String?
	var tags: [String] = []

	init(_ filter: SessionFilter) {
		collection = filter.collection?.id
		tags = filter.tags.sorted()
	}

	init(stored: String) {
		let decoded = try? JSONDecoder().decode(SidebarFilterStorage.self, from: Data(stored.utf8))
		self = decoded ?? SidebarFilterStorage(SessionFilter())
	}

	init(from decoder: Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		collection = try? container.decodeIfPresent(String.self, forKey: .collection)
		tags = (try? container.decodeIfPresent([String].self, forKey: .tags)) ?? []
	}

	var stored: String {
		(try? JSONEncoder().encode(self)).flatMap { String(data: $0, encoding: .utf8) } ?? ""
	}

	/// A filter with the saved collection and tags and empty search text. Selected tags that no longer exist are kept
	/// (the filter bar keeps selected tags visible).
	var filter: SessionFilter {
		let known = SmartCollection.builtIn.first { $0.id == collection }
		let tagged = collection.flatMap { $0.hasPrefix("tag:") ? SmartCollection.tagged(String($0.dropFirst(4))) : nil }
		return SessionFilter(collection: known ?? tagged, tags: Set(tags))
	}
}
