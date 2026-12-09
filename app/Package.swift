// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "yanagi-app",
    platforms: [.macOS(.v13)],
    dependencies: [
        .package(url: "https://github.com/apple/swift-protobuf.git", from: "1.43.0")
    ],
    targets: [
        .executableTarget(name: "Yanagi", dependencies: ["YanagiMozcIPC", "YanagiMozcProto"]),
        .target(
            name: "YanagiMozcIPC",
            dependencies: ["YanagiMozcProto", "CMozcMach", .product(name: "SwiftProtobuf", package: "swift-protobuf")]
        ),
        .systemLibrary(name: "CMozcMach"),
        .target(
            name: "YanagiMozcProto",
            dependencies: [.product(name: "SwiftProtobuf", package: "swift-protobuf")],
            exclude: ["README.md"]
        )
    ]
)
