// swift-tools-version: 6.3
import PackageDescription

let package = Package(
    name: "OpenSSL-Example",
    dependencies: [
        .package(path: "../..")
    ],
    targets: [
        .executableTarget(
            name: "Example",
            dependencies: [
                .product(name: "OpenSSL", package: "OpenSSL-SPM")
            ]
        )
    ]
)
