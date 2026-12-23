// swift-tools-version: 6.2
import PackageDescription

// OpenSSL 3.6.5 for Apple, Linux, and Windows.
// - Apple: upstream OpenSSL.xcframework (static libcrypto/libssl wrapped in a framework).
// - Linux / Windows: SE-0482 staticLibrary artifact bundle (SwiftPM 6.2+).
// Both binary targets expose the same `OpenSSL` C module, so Swift/C clients
// use `import OpenSSL` or `#include <OpenSSL/...>` uniformly on every platform.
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
            targets: [
                "OpenSSLApple",
                "OpenSSLCrossPlatform",
                "OpenSSLSystemLibraries"
            ]
        )
    ],
    targets: [
        .binaryTarget(
            name: "OpenSSLApple",
            path: "Frameworks/OpenSSL.xcframework"
        ),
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
                .linkedLibrary("ntdll", .when(platforms: [.windows])),
                .linkedLibrary("user32", .when(platforms: [.windows])),
                .linkedLibrary("ws2_32", .when(platforms: [.windows]))
            ]
        )
    ]
)
