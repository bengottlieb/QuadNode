import Foundation
import QuadSessions

/// The part of the sidebar filter that survives relaunches (collection, tags, Local Only and automation visibility), as one JSON
/// string for user defaults (`SidebarFilterSetting`). Decoding is tolerant: garbage or an unknown collection yields what it can, never a throw.
struct SidebarFilterStorage: Equatable, Codable {
	/// Id of the collection, or `allID` for the explicit unfiltered choice. Missing or unknown means the default (Active).
	var collection: String?
	static let allID = "all"
	var tags: [String] = []
	var showsAutomationSessions: Bool
	var isLocalOnly = false

	init(_ filter: SessionFilter, showsAutomationSessions: Bool = false) {
		self.showsAutomationSessions = showsAutomationSessions
		collection = filter.collection?.id ?? Self.allID
		tags = filter.tags.sorted()
		isLocalOnly = filter.isLocalOnly
	}

	init(stored: String) {
		let decoded = try? JSONDecoder().decode(SidebarFilterStorage.self, from: Data(stored.utf8))
		self = decoded ?? SidebarFilterStorage(SessionFilter(collection: .active))
	}

	init(from decoder: Decoder) throws {
		let container = try decoder.container(keyedBy: CodingKeys.self)
		showsAutomationSessions = (try? container.decode(Bool.self, forKey: .showsAutomationSessions)) ?? false
		collection = try? container.decodeIfPresent(String.self, forKey: .collection)
		tags = (try? container.decodeIfPresent([String].self, forKey: .tags)) ?? []
		isLocalOnly = (try? container.decodeIfPresent(Bool.self, forKey: .isLocalOnly)) ?? false
	}

	var stored: String {
		(try? JSONEncoder().encode(self)).flatMap { String(data: $0, encoding: .utf8) } ?? ""
	}

	/// A filter with the saved collection (Active when none was saved), tags and Local Only and empty search text. Selected tags that no longer exist are kept
	/// (the filter bar keeps selected tags visible).
	var filter: SessionFilter {
		SessionFilter(collection: restoredCollection, tags: Set(tags), isLocalOnly: isLocalOnly)
	}

	private var restoredCollection: SmartCollection? {
		guard let collection else { return .active }
		if collection == Self.allID { return nil }
		if collection.hasPrefix("tag:") { return .tagged(String(collection.dropFirst(4))) }
		return SmartCollection.builtIn.first { $0.id == collection } ?? .active
	}
}
