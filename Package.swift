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
            targets: ["OpenSSLApple", "OpenSSLCrossPlatform"]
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
        )
    ]
)
