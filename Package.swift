// swift-tools-version:6.3

import PackageDescription

let package = Package(
  name: "portfolio",
  platforms: [
    .macOS(.v15)
  ],
  products: [
    .executable(name: "SiteServer", targets: ["SiteServer"]),
    .executable(name: "SiteSSHServer", targets: ["SiteSSHServer"]),
  ],
  dependencies: [
    .package(url: "https://github.com/apple/swift-argument-parser.git", from: "1.4.0"),
    .package(url: "https://github.com/apple/swift-async-algorithms.git", from: "1.0.0"),
    .package(url: "https://github.com/apple/swift-collections.git", from: "1.1.0"),
    .package(url: "https://github.com/apple/swift-log.git", from: "1.6.0"),
    .package(url: "https://github.com/apple/swift-nio", from: "2.0.0"),
    .package(url: "https://github.com/apple/swift-nio-ssh.git", from: "0.15.3"),

    .package(url: "https://github.com/hummingbird-project/hummingbird.git", from: "2.0.0"),
    .package(url: "https://github.com/pointfreeco/swift-case-paths.git", from: "1.0.0"),
    .package(url: "https://github.com/pointfreeco/swift-dependencies.git", from: "1.0.0"),
    .package(url: "https://github.com/pointfreeco/swift-url-routing.git", from: "0.7.0"),

    .package(url: "https://github.com/erikbdev/swift-tui-core.git", branch: "session-isolation"),

    .package(url: "https://github.com/swiftlang/swift-markdown.git", from: "0.8.0"),
  ],
  targets: [
    /// Shared
    .target(
      name: "Shared",
      dependencies: [
        .product(name: "Markdown", package: "swift-markdown"),
        .product(name: "Dependencies", package: "swift-dependencies"),
        .product(name: "DependenciesMacros", package: "swift-dependencies"),
      ],
      path: "shared"
    ),
    /// SiteServer
    .executableTarget(
      name: "SiteServer",
      dependencies: [
        .product(name: "ArgumentParser", package: "swift-argument-parser"),
        .product(name: "Dependencies", package: "swift-dependencies"),
        .product(name: "DependenciesMacros", package: "swift-dependencies"),
        .product(name: "Hummingbird", package: "hummingbird"),
        .product(name: "HummingbirdRouter", package: "hummingbird"),
        .product(name: "OrderedCollections", package: "swift-collections"),
        .product(name: "CasePaths", package: "swift-case-paths"),
        .product(name: "URLRouting", package: "swift-url-routing"),
        "Shared",
      ],
      path: "server"
    ),
    // SSH Server
    .executableTarget(
      name: "SiteSSHServer",
      dependencies: [
        .product(name: "ArgumentParser", package: "swift-argument-parser"),
        .product(name: "Dependencies", package: "swift-dependencies"),
        .product(name: "DependenciesMacros", package: "swift-dependencies"),
        .product(name: "NIO", package: "swift-nio"),
        .product(name: "NIOConcurrencyHelpers", package: "swift-nio"),
        .product(name: "NIOSSH", package: "swift-nio-ssh"),
        .product(name: "Logging", package: "swift-log"),
        .product(name: "SwiftTUIViews", package: "swift-tui-core"),
        .product(name: "SwiftTUIRuntime", package: "swift-tui-core"),
        "Shared",
      ],
      path: "ssh-server"
    ),
  ],
  swiftLanguageModes: [.v6]
)

package.targets
  .filter { $0.type != .binary && $0.type != .plugin && $0.type != .system }
  .forEach {
    $0.swiftSettings =
      ($0.swiftSettings ?? []) + [
        .unsafeFlags([
          "-Xfrontend",
          "-warn-long-function-bodies=500",
          "-Xfrontend",
          "-warn-long-expression-type-checking=250",
        ])
      ]
  }
