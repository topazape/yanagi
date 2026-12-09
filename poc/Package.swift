// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "yanagi-poc",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "yanagi-poc", targets: ["YanagiPoC"]),
        .library(name: "YanagiMozcIPC", targets: ["YanagiMozcIPC"])
    ],
    dependencies: [
        // SwiftProtobuf: generates Swift types from Mozc's .proto files
        // and provides runtime serialization.
        .package(url: "https://github.com/apple/swift-protobuf.git", from: "1.43.0")
    ],
    targets: [
        .executableTarget(
            name: "YanagiPoC",
            dependencies: ["YanagiMozcIPC"]
        ),
        .target(
            name: "YanagiMozcIPC",
            dependencies: [
                .product(name: "SwiftProtobuf", package: "swift-protobuf"),
                "YanagiMozcProto",
                "CMozcMach"
            ]
        ),
        // System-library shim for the Mach bootstrap APIs Mozc's IPC uses
        // on macOS. See Sources/CMozcMach/shim.h for why this exists.
        .systemLibrary(
            name: "CMozcMach"
        ),
        .target(
            name: "YanagiMozcProto",
            dependencies: [
                .product(name: "SwiftProtobuf", package: "swift-protobuf")
            ],
            // Generated files land in Generated/ after running
            // scripts/fetch-mozc-proto.sh. Not checked in — see .gitignore.
            exclude: ["README.md"]
        )
    ]
)
