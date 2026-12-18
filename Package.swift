// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "PTT",
    platforms: [.macOS(.v14)],
    dependencies: [
        .package(url: "https://github.com/FluidInference/FluidAudio.git", exact: "0.18.7", traits: [])
    ],
    targets: [
        .executableTarget(name: "PTT", dependencies: [.product(name: "FluidAudio", package: "FluidAudio")]),
        .testTarget(name: "PTTTests", dependencies: ["PTT"], resources: [.process("Audio")])
    ]
)
