// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "PipeDown",
    platforms: [.macOS(.v14)],
    dependencies: [
        .package(url: "https://github.com/sparkle-project/Sparkle", from: "2.6.0")
    ],
    targets: [
        .executableTarget(
            name: "PipeDown",
            dependencies: [.product(name: "Sparkle", package: "Sparkle")],
            path: "Sources/PipeDown",
            swiftSettings: [.swiftLanguageMode(.v5)],
            linkerSettings: [.unsafeFlags(["-Xlinker", "-rpath", "-Xlinker", "@executable_path/../Frameworks"])]
        )
    ]
)
