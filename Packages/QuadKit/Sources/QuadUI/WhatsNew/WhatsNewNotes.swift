import Foundation

/// The release notes: `WhatsNew.md` (bundled), one `## <version>` section per version, newest first. Text before the
/// first section is ignored.
struct WhatsNewNotes: Sendable {
	struct Section: Equatable, Sendable {
		let version: String
		/// The whole section, its `## <version>` heading included.
		let markdown: String
	}

	let sections: [Section]

	init(markdown: String) {
		var sections: [Section] = []
		var version: String?
		var lines: [String] = []
		func close() {
			if let version { sections.append(Section(version: version, markdown: lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines))) }
		}
		for line in markdown.components(separatedBy: .newlines) {
			if line.hasPrefix("## ") {
				close()
				version = line.dropFirst(3).trimmingCharacters(in: .whitespaces)
				lines = []
			}
			lines.append(line)
		}
		close()
		self.sections = sections
	}

	static let bundled = WhatsNewNotes(markdown: Bundle.module.url(forResource: "WhatsNew", withExtension: "md").flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? "")

	/// The sections for versions after `version` (every section when nil), in file order.
	func sections(after version: String?) -> [Section] {
		guard let version else { return sections }
		return sections.filter { AppVersion($0.version) > AppVersion(version) }
	}

	/// The sections' Markdown as one document.
	static func markdown(_ sections: [Section]) -> String {
		sections.map(\.markdown).joined(separator: "\n\n")
	}
}
