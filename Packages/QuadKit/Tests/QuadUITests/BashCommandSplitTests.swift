import Foundation
import Testing
@testable import QuadUI

struct BashCommandSplitTests {
	@Test(arguments: [
		("touch x && ls -l x", ["touch x", "ls -l x"]),
		("a; b | c || d & e", ["a", "b", "c", "d", "e"]),
		("make |& tee log\npwd", ["make", "tee log", "pwd"]),
		("echo 'a && b' && echo \"c; d\"", ["echo 'a && b'", "echo \"c; d\""]),
		("echo $(date; ls) && pwd", ["echo $(date; ls)", "pwd"]),
		("echo `date; ls` | wc", ["echo `date; ls`", "wc"]),
		(#"echo a\;b"#, [#"echo a\;b"#]),
		("touch a.txt > /dev/null && wc -c a.txt", ["touch a.txt", "wc -c a.txt"]),
		("make 2>&1 | tee log", ["make", "tee log"]),
		("ls &>out", ["ls"]),
		("sort < in.txt >> out.txt", ["sort"]),
		("git push *", ["git push *"]),
	])
	func splitsLikeTheCLI(command: String, expected: [String]) {
		#expect(BashCommandSplit.subcommands(command) == expected)
	}
}
