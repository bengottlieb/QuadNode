import Foundation
import Testing
@testable import QuadSessions

struct GitRemoteTests {
	@Test(arguments: [
		"https://github.com/Owner/Repo.git",
		"https://user@github.com/owner/repo",
		"https://user:token@github.com/owner/repo.git",
		"git@github.com:owner/repo.git",
		"ssh://git@github.com/owner/repo",
		"ssh://git@github.com:22/owner/repo.git",
		"https://github.com:443/owner/repo/",
		"https://GitHub.com/OWNER/Repo.GIT/",
		"  git@github.com:/owner/repo.git/  ",
	])
	func spellingsOfOneRepositoryNormalizeAlike(url: String) {
		#expect(GitRemote.normalized(url) == "github.com/owner/repo")
	}

	@Test func keepsNestedPathsAndOtherHosts() {
		#expect(GitRemote.normalized("https://gitlab.example.com/group/sub/project.git") == "gitlab.example.com/group/sub/project")
		#expect(GitRemote.normalized("gitserver:team/app") == "gitserver/team/app")
	}

	@Test(arguments: ["", "/Users/me/repos/app.git", "../app", "~/repos/app", "file:///Users/me/app.git", "file:/srv/app", "not a url", "https://", "https://github.com/", ":owner/repo", "path/with:colon"])
	func localPathsAndGarbageAreNoRemote(url: String) {
		#expect(GitRemote.normalized(url) == nil)
	}

	@Test func prefersOriginThenTheFirstUsableRemote() {
		let withOrigin = """
		[core]
			bare = false
		[remote "upstream"]
			url = https://github.com/upstream/repo.git
		[Remote "origin"]
			fetch = +refs/heads/*:refs/remotes/origin/*
			URL = "git@github.com:me/repo.git"
		[branch "main"]
			remote = origin
		"""
		#expect(GitRemote.remote(inConfig: withOrigin) == "github.com/me/repo")
		let withoutOrigin = """
		[remote "local"]
			url = /Volumes/Backup/repo.git
		[remote "fork"]
			url = https://github.com/fork/repo
		[remote "other"]
			url = https://github.com/other/repo
		"""
		#expect(GitRemote.remote(inConfig: withoutOrigin) == "github.com/fork/repo")
		#expect(GitRemote.remote(inConfig: "[core]\n\tbare = false\n") == nil)
		#expect(GitRemote.remote(inConfig: "[remote \"origin\"]\n\turl = ../local\n") == nil)
	}
}
