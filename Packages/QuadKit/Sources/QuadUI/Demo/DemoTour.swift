import Foundation
import QuadModels

#if DEBUG
	/// "Fix the broken footer links": three turns (searching and reading, edits with a failing then passing test,
	/// two parallel subagents after a long idle gap), for the transcript modes in `-demo`.
	enum DemoTour {
		static let sessionId = "demo-web"
		static let footer = DemoFixtures.websiteRepo + "/src/components/Footer.tsx"
		static let routes = DemoFixtures.websiteRepo + "/src/routes.ts"
		static let footerTest = DemoFixtures.websiteRepo + "/src/components/Footer.test.tsx"
		static let header = DemoFixtures.websiteRepo + "/src/components/Header.tsx"

		static func entries(start: Date) -> [TranscriptEntry] {
			var tour = DemoTourBuilder(sessionId: sessionId, cwd: DemoFixtures.websiteRepo, start: start)
			investigate(&tour)
			fix(&tour)
			audit(&tour)
			return DemoFixtures.entries(tour.lines.joined(separator: "\n"))
		}

		private static func investigate(_ tour: inout DemoTourBuilder) {
			tour.prompt(0, "The footer links on the about page are broken. Find out why.")
			tour.reply(3, tools: [("t1", "Grep", ["pattern": "href=\"about", "path": "src"])])
			tour.result(4, "t1", "src/components/Footer.tsx:14")
			tour.reply(6, tools: [("t2", "Read", ["file_path": footer]), ("t3", "Read", ["file_path": routes])])
			tour.result(7, "t2", "<Footer.tsx contents>")
			tour.result(7.5, "t3", "<routes.ts contents>")
			tour.reply(15, text: "The footer builds its links as relative paths (`about`, `contact`), so on `/blog/post` they resolve to `/blog/about`. They should come from the route table as absolute paths.", output: 410)
		}

		private static func fix(_ tour: inout DemoTourBuilder) {
			tour.prompt(180, "Fix them, and add a test.")
			tour.reply(184, tools: [("t4", "Edit", ["file_path": footer, "old_string": "<a href=\"about\">About</a>\n<a href=\"contact\">Contact</a>", "new_string": "<a href={routes.about}>About</a>\n<a href={routes.contact}>Contact</a>"])])
			tour.result(185, "t4", "The file Footer.tsx has been updated successfully.")
			tour.reply(188, tools: [("t5", "Edit", ["file_path": routes, "old_string": "export const routes = {\n  home: \"/\",\n}", "new_string": "export const routes = {\n  home: \"/\",\n  about: \"/about\",\n  blog: \"/blog\",\n  contact: \"/contact\",\n}"])])
			tour.result(189, "t5", "The file routes.ts has been updated successfully.")
			let test = "import { render } from \"@testing-library/react\"\nimport { Footer } from \"./Footer\"\n\ntest(\"links are absolute\", () => {\n  const { getByText } = render(<Footer />)\n  expect(getByText(\"About\").getAttribute(\"href\")).toBe(\"/about\")\n})\n"
			tour.reply(194, tools: [("t6", "Write", ["file_path": footerTest, "content": test])])
			tour.result(195, "t6", "File created successfully.", structured: ["type": "create", "filePath": footerTest])
			tour.reply(197, tools: [("t7", "Bash", ["command": "npm test -- Footer", "description": "Run the footer tests"])])
			tour.result(211, "t7", "FAIL src/components/Footer.test.tsx\n  ● links are absolute\n    Cannot find module '@testing-library/react'", isError: true)
			tour.reply(215, tools: [("t8", "Edit", ["file_path": footerTest, "old_string": "import { render } from \"@testing-library/react\"", "new_string": "import { render } from \"../test/render\""])])
			tour.result(216, "t8", "The file Footer.test.tsx has been updated successfully.")
			tour.reply(218, tools: [("t9", "Bash", ["command": "npm test -- Footer", "description": "Run the footer tests"])])
			tour.result(230, "t9", "PASS src/components/Footer.test.tsx\n  ✓ links are absolute (12 ms)")
			tour.reply(236, text: "Fixed: the footer now takes its links from `routes`, which gained `about` and `contact`. Added `Footer.test.tsx`; it passes.", output: 260)
		}

		private static let audited = """
			Only the header's Blog link had the same problem; it now uses `routes.blog`. The sitemap already matched, and the site builds.

			**What changed:**

			- **Header:** the Blog link comes from `routes.blog` instead of the relative `blog`.
			- **Sitemap:** no change needed; it lists the same paths as `routes.ts`.

			| Page | Relative links | Status |
			| --- | --- | --- |
			| About | `about`, `contact` | Fixed in turn 2 |
			| Blog | `blog` | Fixed |
			| Home | none | Already correct |

			Should I also add a lint rule that rejects relative `href`s? See the [eslint docs](https://eslint.org/docs/latest/rules/) for the options.
			"""

		private static func audit(_ tour: inout DemoTourBuilder) {
			tour.prompt(2_880, "Check the other pages for the same problem.")
			tour.reply(2_884, tools: [
				("t10", "Agent", ["description": "Audit page links", "subagent_type": "Explore", "prompt": "Find relative links in src/pages"]),
				("t11", "Agent", ["description": "Check the sitemap", "subagent_type": "Explore", "prompt": "Compare sitemap.xml with routes.ts"]),
			])
			tour.result(2_911, "t11", "sitemap.xml matches routes.ts.")
			tour.result(2_925, "t10", "One relative link: Header.tsx line 9 (`href=\"blog\"`).")
			tour.reply(2_929, tools: [("t12", "Edit", ["file_path": header, "old_string": "<a href=\"blog\">Blog</a>", "new_string": "<a href={routes.blog}>Blog</a>"])])
			tour.result(2_930, "t12", "The file Header.tsx has been updated successfully.")
			tour.reply(2_933, tools: [("t13", "Bash", ["command": "npm run build", "description": "Build the site"])])
			tour.result(2_951, "t13", "Compiled successfully.")
			tour.reply(2_956, text: audited, output: 300)
		}
	}
#endif
