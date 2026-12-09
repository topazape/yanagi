// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "yanagi-app",
    platforms: [
        .macOS(.v13)
    ],
    dependencies: [
        // M2: real conversion via Mozc's Mach IPC, proven out in poc/ (M0)
        // and reused as-is rather than duplicated — see
        // poc/Sources/YanagiMozcIPC/.
        .package(path: "../poc")
    ],
    targets: [
        .executableTarget(
            name: "Yanagi",
            dependencies: [
                // Package identity for a local path dependency is the
                // directory name ("poc"), not the `name:` field in
                // poc/Package.swift ("yanagi-poc") — confirmed by SwiftPM's
                // own resolver error when this said "yanagi-poc".
                .product(name: "YanagiMozcIPC", package: "poc")
            ]
            // Cocoa / InputMethodKit / SwiftUI are system frameworks,
            // linked implicitly via `import` on Apple platforms — no
            // explicit linker settings needed.
        )
    ]
)
