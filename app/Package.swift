// swift-tools-version:6.1
import PackageDescription

let package = Package(
    name: "yanagi-app",
    platforms: [.macOS(.v15)],
    dependencies: [
        .package(url: "https://github.com/apple/swift-protobuf.git", from: "1.43.0"),
        .package(url: "https://github.com/grpc/grpc-swift-2.git", from: "2.4.4"),
        .package(url: "https://github.com/grpc/grpc-swift-nio-transport.git", from: "2.13.3")
    ],
    targets: [
        .executableTarget(name: "Yanagi", dependencies: ["YanagiMozcIPC", "YanagiMozcProto"]),
        .target(
            name: "YanagiMozcIPC",
            dependencies: [
                "YanagiMozcProto",
                .product(name: "SwiftProtobuf", package: "swift-protobuf"),
                .product(name: "GRPCCore", package: "grpc-swift-2"),
                .product(name: "GRPCNIOTransportHTTP2Posix", package: "grpc-swift-nio-transport")
            ]
        ),
        .target(
            name: "YanagiMozcProto",
            dependencies: [.product(name: "SwiftProtobuf", package: "swift-protobuf")]
        ),
        .testTarget(name: "YanagiMozcIPCTests", dependencies: ["YanagiMozcIPC", "YanagiMozcProto"])
    ],
    swiftLanguageModes: [.v5]
)
