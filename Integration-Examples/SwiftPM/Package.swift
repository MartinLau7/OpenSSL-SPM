// swift-tools-version: 6.3
import PackageDescription

let package = Package(
    name: "OpenSSL-Example",
    dependencies: [
        .package(path: "../..")
    ],
    targets: [
        .target(
            name: "COpenSSLProbe",
            dependencies: [
                .product(name: "OpenSSL", package: "OpenSSL-SPM")
            ]
        ),
        .executableTarget(
            name: "Example",
            dependencies: [
                "COpenSSLProbe",
                .product(name: "OpenSSL", package: "OpenSSL-SPM")
            ]
        )
    ]
)
