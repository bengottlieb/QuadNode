import Foundation

/// Adds and removes entries of a settings.json `hooks` object in place. Every byte outside the
/// inserted or removed text stays as it was, so an add followed by a remove restores the file exactly.
struct HookSettingsEditor {
	struct NotEditable: Error {}

	private(set) var bytes: [UInt8]

	/// Throws unless `data` is a JSON object (an empty file counts as `{}`).
	init(data: Data) throws {
		let isBlank = data.allSatisfy { [0x20, 0x09, 0x0A, 0x0D].contains($0) }
		bytes = isBlank ? Array("{}".utf8) : Array(data)
		guard (try? JSONSerialization.jsonObject(with: Data(bytes))) is [String: Any] else { throw NotEditable() }
	}

	var data: Data { Data(bytes) }

	/// Appends `element` (JSON text) to `hooks[event]`, creating the array or `hooks` itself if needed.
	mutating func append(_ element: String, to event: String) throws {
		let root = try JSONSpan.parse(bytes)
		guard let hooks = root.member("hooks") else {
			return insert(member: "hooks", value: "{\(Self.quoted(event)): [\(element)]}", into: root)
		}
		guard case .object = hooks.value.kind else { throw NotEditable() }
		guard let array = hooks.value.member(event) else {
			return insert(member: event, value: "[\(element)]", into: hooks.value)
		}
		guard case .array(let elements) = array.value.kind else { throw NotEditable() }
		insert(Array(element.utf8), after: elements.map(\.range), in: array.value.range)
	}

	/// Removes every element of a `hooks[event]` array that `matches`; an array emptied that way is
	/// removed, and so is a `hooks` object emptied that way. Returns whether anything changed.
	mutating func removeElements(where matches: (Data) -> Bool) throws -> Bool {
		var changed = false
		while let range = try nextRemoval(matches) {
			bytes.removeSubrange(range)
			changed = true
		}
		return changed
	}

	/// The bytes to cut for the first matching element (with its separator), widened to its event
	/// member or the `hooks` member when nothing else would be left in them.
	private func nextRemoval(_ matches: (Data) -> Bool) throws -> Range<Int>? {
		let root = try JSONSpan.parse(bytes)
		guard let hooks = root.member("hooks") else { return nil }
		for (eventIndex, event) in hooks.value.members.enumerated() {
			let elements = event.value.elements
			guard let index = elements.firstIndex(where: { matches(Data(bytes[$0.range])) }) else { continue }
			guard elements.count == 1 else { return Self.cut(index, of: elements.map(\.range)) }
			let events = hooks.value.members
			guard events.count == 1, let hooksIndex = root.members.firstIndex(where: { $0.key == "hooks" }) else {
				return Self.cut(eventIndex, of: events.map { $0.keyStart..<$0.value.range.upperBound })
			}
			return Self.cut(hooksIndex, of: root.members.map { $0.keyStart..<$0.value.range.upperBound })
		}
		return nil
	}

	/// Item `index` plus the separator before it (or after it, for the first of several).
	private static func cut(_ index: Int, of items: [Range<Int>]) -> Range<Int> {
		if index > 0 { return items[index - 1].upperBound..<items[index].upperBound }
		if items.count > 1 { return items[0].lowerBound..<items[1].lowerBound }
		return items[0]
	}

	private mutating func insert(member key: String, value: String, into object: JSONSpan) {
		let items = object.members.map { $0.keyStart..<$0.value.range.upperBound }
		insert(Array("\(Self.quoted(key)): \(value)".utf8), after: items, in: object.range)
	}

	/// Inserts `item` after the last of `items`, separated like the existing items are (or right after the opening bracket).
	private mutating func insert(_ item: [UInt8], after items: [Range<Int>], in container: Range<Int>) {
		guard let last = items.last else { return bytes.insert(contentsOf: item, at: container.lowerBound + 1) }
		let gapStart = items.count > 1 ? items[items.count - 2].upperBound : container.lowerBound + 1
		var indent = Array(bytes[gapStart..<last.lowerBound])
		if let comma = indent.firstIndex(of: UInt8(ascii: ",")) { indent.removeSubrange(...comma) }
		bytes.insert(contentsOf: [UInt8(ascii: ",")] + indent + item, at: last.upperBound)
	}

	static func quoted(_ string: String) -> String {
		let data = try? JSONSerialization.data(withJSONObject: string, options: [.fragmentsAllowed, .withoutEscapingSlashes])
		return data.map { String(decoding: $0, as: UTF8.self) } ?? "\"\""
	}
}
