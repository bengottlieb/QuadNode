// swift-tools-version: 6.2

import PackageDescription

let package = Package(
	name: "QuadKit",
	platforms: [.macOS(.v26), .iOS(.v26)],
	products: [
		.library(name: "QuadModels", targets: ["QuadModels"]),
		.library(name: "QuadSessions", targets: ["QuadSessions"]),
		.library(name: "QuadDriver", targets: ["QuadDriver"]),
		.library(name: "QuadLink", targets: ["QuadLink"]),
		.library(name: "QuadUI", targets: ["QuadUI"]),
		.library(name: "QuadGuardCore", targets: ["QuadGuardCore"]),
		.executable(name: "quadnode-guard", targets: ["QuadGuard"]),
	],
	dependencies: [
		.package(url: "https://github.com/ios-tooling/SharedSettings", from: "1.1.9"),
		.package(url: "https://github.com/ios-tooling/Suite", from: "1.5.0"),
		.package(url: "https://github.com/bengottlieb/SyncEngine", from: "0.2.1"),
		.package(url: "https://github.com/ios-tooling/nearby.git", from: "0.20.0"),
	],
	targets: [
		.target(name: "QuadModels"),
		.target(name: "QuadSessions", dependencies: ["QuadModels", .product(name: "Suite", package: "Suite", condition: .when(platforms: [.macOS]))]),
		.target(name: "QuadDriver", dependencies: ["QuadModels"]),
		.target(name: "QuadGuardCore", dependencies: ["QuadModels"]),
		.executableTarget(name: "QuadGuard", dependencies: ["QuadGuardCore"]),
		.target(name: "QuadLink", dependencies: ["QuadModels", "QuadSessions", .product(name: "Nearby", package: "nearby"), .product(name: "SyncEngine", package: "SyncEngine")]),
		.target(name: "QuadUI", dependencies: ["QuadModels", "QuadSessions", "QuadDriver", "QuadLink", .target(name: "QuadGuardCore", condition: .when(platforms: [.macOS])), "SharedSettings"], resources: [.process("Resources")]),
		.testTarget(name: "QuadUITests", dependencies: ["QuadUI", "QuadModels", "QuadSessions", "QuadDriver", "QuadLink", .target(name: "QuadGuardCore", condition: .when(platforms: [.macOS])), .product(name: "Nearby", package: "nearby")], resources: [.copy("Fixtures")]),
		.testTarget(name: "QuadModelsTests", dependencies: ["QuadModels"], resources: [.copy("Fixtures")]),
		.testTarget(name: "QuadSessionsTests", dependencies: ["QuadSessions", "QuadModels"]),
		.testTarget(name: "QuadGuardTests", dependencies: ["QuadGuardCore", "QuadDriver"]),
		.testTarget(name: "QuadLinkTests", dependencies: ["QuadLink", "QuadModels", "QuadSessions", .product(name: "Nearby", package: "nearby")]),
		.testTarget(name: "QuadDriverTests", dependencies: ["QuadDriver", "QuadModels"], exclude: ["FakeCLI"]),
	],
	swiftLanguageModes: [.v6]
)
