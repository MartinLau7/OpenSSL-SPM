// swift-tools-version: 6.2
import PackageDescription

// OpenSSL 3.6.5 for Apple, Linux, and Windows.
// - Apple: upstream OpenSSL.xcframework (static libcrypto/libssl wrapped in a framework).
// - Linux / Windows: SE-0482 staticLibrary artifact bundle (SwiftPM 6.2+ on Linux,
//   SwiftPM 6.3+ on Windows).
// Both binary targets expose the same `OpenSSL` C module, so Swift/C clients
// use `import OpenSSL` or `#include <OpenSSL/...>` uniformly on every platform.
//
// The manifest is compiled for the host platform: declaring the Apple-only
// XCFramework on Windows would fail SwiftPM 6.3+ with "no library for this
// platform was found", and on Linux would emit an unnecessary warning.
#if canImport(Darwin)
let appleProductTargets = ["OpenSSLApple"]
#else
let appleProductTargets: [String] = []
#endif

let crossPlatformTargets = ["OpenSSLCrossPlatform", "OpenSSLSystemLibraries"]

let package = Package(
    name: "OpenSSL",
    platforms: [
        .iOS(.v15),
        .macOS(.v12),
        .tvOS(.v15),
        .watchOS("9.0"),
        .custom("xros", versionString: "1.3")
    ],
    products: [
        .library(
            name: "OpenSSL",
            targets: appleProductTargets + crossPlatformTargets
        )
    ],
    targets: {
        var result: [Target] = [
            .binaryTarget(
                name: "OpenSSLCrossPlatform",
                path: "Artifacts/OpenSSL.artifactbundle"
            ),
            // SE-0482 artifact bundle manifests cannot declare transitive system
            // library dependencies. SwiftPM propagates linkerSettings from library
            // targets in a product to downstream link steps, so this tiny target
            // supplies the MSVC system libraries required by OpenSSL.lib on Windows.
            .target(
                name: "OpenSSLSystemLibraries",
                linkerSettings: [
                    .linkedLibrary("advapi32", .when(platforms: [.windows])),
                    .linkedLibrary("crypt32", .when(platforms: [.windows])),
                    .linkedLibrary("gdi32", .when(platforms: [.windows])),
                    .linkedLibrary("user32", .when(platforms: [.windows])),
                    .linkedLibrary("ws2_32", .when(platforms: [.windows]))
                ]
            )
        ]
        #if canImport(Darwin)
        result.append(
            .binaryTarget(
                name: "OpenSSLApple",
                path: "Frameworks/OpenSSL.xcframework"
            )
        )
        #endif
        return result
    }()
)
