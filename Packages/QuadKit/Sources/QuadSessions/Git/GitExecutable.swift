import Foundation

#if os(macOS)
	/// Finds `git` without the `/usr/bin/git` shim, which asks to install the developer tools when none are selected:
	/// Homebrew's, else the selected developer directory's (`xcode-select`), else the Command Line Tools' or Xcode's.
	enum GitExecutable {
		static let located: URL? = locate()

		static func locate() -> URL? {
			let files = FileManager.default
			var paths = ["/opt/homebrew/bin/git", "/usr/local/bin/git"]
			if let developer = try? files.destinationOfSymbolicLink(atPath: "/var/db/xcode_select_link") {
				paths.append(developer + "/usr/bin/git")
			}
			paths += ["/Library/Developer/CommandLineTools/usr/bin/git", "/Applications/Xcode.app/Contents/Developer/usr/bin/git"]
			return paths.first(where: files.isExecutableFile(atPath:)).map { URL(filePath: $0) }
		}
	}
#endif
