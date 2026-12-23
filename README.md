# OpenSSL 3.6.5 for Swift

**Languages:** English | [繁體中文](README.zh-TW.md)

A Swift Package Manager distribution of [krzyzanowskim/OpenSSL](https://github.com/krzyzanowskim/OpenSSL), bringing **OpenSSL 3.6.5** to Apple, Linux, and Windows through a single `OpenSSL` product.

## Features

- **One version across platforms** — OpenSSL 3.6.5 everywhere, exposed as the same C module `OpenSSL`.
- **Apple** — upstream `OpenSSL.xcframework` for iOS, macOS, Catalyst, tvOS, visionOS, and watchOS.
- **Linux & Windows** — [SE-0482](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0482-swiftpm-static-library-binary-target-non-apple-platforms.md) `staticLibrary` artifact bundle for Linux (x86_64, aarch64) and Windows (x64, arm64, MSVC).
- **Single import** — `import OpenSSL` in Swift on every platform; C / Objective-C uses the canonical lowercase `#include <openssl/...>` on Apple, Linux, and Windows (including the `shim.h` compatibility layer), independent of filesystem case sensitivity.
- **Automatic system linking** — Windows system libraries are linked by the package; no client-side linker flags required.

## Requirements

| Requirement | Version |
| --- | --- |
| Swift | 6.3 or newer (`swift-tools-version: 6.3`) |
| iOS / tvOS | 15.0+ |
| macOS | 12.0+ |
| watchOS | 9.0+ |
| visionOS | 1.3+ |
| Linux | glibc 2.35 (Ubuntu 22.04), x86_64 / aarch64 |
| Windows | MSVC, x64 / arm64 |

## Installation

Add the package dependency in `Package.swift`:

```swift
// swift-tools-version: 6.3
import PackageDescription

let package = Package(
    name: "MyPackage",
    dependencies: [
        .package(url: "https://github.com/MartinLau7/OpenSSL-SPM.git", from: "3.6.5001")
    ],
    targets: [
        .target(
            name: "MyTarget",
            dependencies: [
                .product(name: "OpenSSL", package: "OpenSSL-SPM")
            ]
        )
    ]
)
```

In Xcode, choose **File → Add Package Dependencies…** and enter the repository URL, then select the `3.6.5001` release.

## Usage

```swift
import OpenSSL

print(OPENSSL_VERSION_TEXT) // OpenSSL 3.6.5 29 Sep 2026
let ctx = SSL_CTX_new(TLS_method())
```

C and Objective-C targets use the same canonical lowercase include on every platform:

```c
#include <openssl/ssl.h>
```

On Apple, the upstream `OpenSSL.xcframework` is unchanged; the package's `OpenSSLCHeaders` target supplies a `-I` header search path with lowercase `openssl/` headers so includes do not depend on macOS case-insensitive filesystem matching. If you depend on `OpenSSL.xcframework.zip` directly as a standalone `.binaryTarget(url:checksum:)`, use its framework-style `<OpenSSL/ssl.h>` instead.

Build and run the bundled integration example:

```bash
swift build --disable-sandbox --package-path Integration-Examples/SwiftPM
Integration-Examples/SwiftPM/.build/debug/Example
```

## Supported Platforms & Binaries

| Platform | Distribution | Artifact |
| --- | --- | --- |
| iOS / macOS / Catalyst / tvOS / visionOS / watchOS | Upstream `OpenSSL.xcframework` | `Frameworks/OpenSSL.xcframework` |
| Linux (x86_64, aarch64) | SE-0482 `staticLibrary` artifact bundle | `Artifacts/OpenSSL.artifactbundle` |
| Windows (x64, arm64, MSVC) | SE-0482 `staticLibrary` artifact bundle | `Artifacts/OpenSSL.artifactbundle` |

`Package.swift` is compiled for the host platform: Apple hosts include both `OpenSSL.xcframework` and the SE-0482 bundle in the `OpenSSL` product, while Linux and Windows hosts include only the SE-0482 bundle. This avoids SwiftPM 6.3+ errors caused by an XCFramework without a slice for the active platform, while every platform still exposes the same `OpenSSL` product and `import OpenSSL` module.

## Release Assets

CI publishes archives to the stable GitHub Release [`3.6.5001`](https://github.com/MartinLau7/OpenSSL-SPM/releases/tag/3.6.5001) (marked latest, not a prerelease). [`3.6.5000`](https://github.com/MartinLau7/OpenSSL-SPM/releases/tag/3.6.5000) remains the initial upstream-aligned release:

| Asset | Purpose |
| --- | --- |
| `OpenSSL.xcframework.zip` | Apple XCFramework, **byte-for-byte identical** to upstream `krzyzanowskim/OpenSSL` 3.6.5000 (including `_CodeSignature`, SHA256 `f50188506490c643715489217d32e458d06cee5579399ff616f0ce2038169fea`) |
| `OpenSSL.artifactbundle.zip` | SE-0482 static-library bundle for Linux and Windows |
| `checksums.txt` | `swift package compute-checksum` results for both archives |

Pushing `main`, manually triggering `workflow_dispatch`, or pushing a `3.6.5000*` tag updates the latest Release's assets and notes. The upstream XCFramework archive is downloaded and verified rather than repackaged.

Downstream projects can also declare a remote binary target directly (take the checksum from the Release's `checksums.txt`):

```swift
.binaryTarget(
    name: "OpenSSLCrossPlatform",
    url: "https://github.com/MartinLau7/OpenSSL-SPM/releases/download/3.6.5001/OpenSSL.artifactbundle.zip",
    checksum: "<value from checksums.txt>"
)
```

For an Apple host, use `OpenSSL.xcframework.zip` from the same Release instead (checksum identical to upstream; standalone use exposes `<OpenSSL/...>` headers, while depending on this package also provides lowercase `<openssl/...>`). This repository's own `Package.swift` uses local `path` targets for offline development and testing. Bundles are archived with fixed timestamps so unchanged content produces a stable checksum; if a static library is rebuilt, the Release and `checksums.txt` are updated together.

## Notes & Limitations

> **Apple dynamic framework:** The upstream `OpenSSL.xcframework` contains a dynamic framework. When consumed via `.binaryTarget(url:checksum:)`, SwiftPM does not automatically inject an `@loader_path` runtime search path into executable targets. macOS command-line targets need `linkerSettings: [.unsafeFlags(["-Xlinker", "-rpath", "-Xlinker", "@loader_path"])]`, or the framework must be embedded in an app target. This is not needed when depending on this package through SwiftPM (local `path`), as used above.

- **Toolchain version:** All platforms require **Swift 6.3 or newer**; CI Linux/package jobs use `swift:6.3-jammy`. SwiftPM 6.2 had a Windows static-library naming defect (it required a `lib` prefix while `-lOpenSSL` still resolved to `OpenSSL.lib`), fixed in SwiftPM 6.3 with native `OpenSSL.lib` support. CI builds and merges x64 and arm64 `OpenSSL.lib` on `windows-2022` (MSVC + NASM 2.16.03), then validates `import OpenSSL` end to end with Swift 6.4.4.
- **Windows system libraries:** SE-0482 artifact manifests cannot declare transitive link dependencies, so the `OpenSSLSystemLibraries` library target uses conditional `linkerSettings` to link `advapi32`, `crypt32`, `gdi32`, `user32`, and `ws2_32` for Windows clients. The MSVC CRT and `kernel32` are provided by the toolchain.
- **Linux baseline:** Libraries are built against glibc 2.35 (`ubuntu-22.04`). `dlopen` and `pthread` are part of libc and can be verified by the SwiftPM symbol audit.
- **Upstream 3.6 branch is EOL:** OpenSSL 3.6 reached end of life on 2026-11-01. This package intentionally stays on 3.6.5; production deployments should evaluate migrating to 3.5.x LTS or 4.x.

## Building from Source

### Apple

Follow the upstream workflow (requires macOS, Xcode, Tuist, and an Apple Distribution signing identity):

```bash
make SIGNING_IDENTITY="Apple Distribution: ..."   # project + build + frameworks
```

### Linux (x86_64 + aarch64)

Run directly on Linux or via Swift's official image on macOS:

```bash
make linux
# Or: docker run --rm -v "$PWD:/work" -w /work swift:6.3-jammy ./scripts/build-linux.sh
```

Output goes to `build/staging/linux/<triple>/libOpenSSL.a`. The script merges `libcrypto.a` and `libssl.a` into the single static library required by SE-0482 and verifies the source archive SHA256.

### Windows (x64 + arm64)

Run in a Visual Studio Developer Prompt or GitHub Windows runner (requires MSVC, Strawberry Perl, and NASM):

```powershell
.\scripts\build-windows.ps1 -Arch x64
.\scripts\build-windows.ps1 -Arch arm64
```

Output goes to `build/staging/windows/<triple>/OpenSSL.lib` (merged with `lib.exe`, following the MSVC static-library convention).

### Packaging & Verification

```bash
make bundle
# Writes Artifacts/OpenSSL.artifactbundle.zip and its SHA256 checksum
swift package experimental-audit-binary-artifact Artifacts/OpenSSL.artifactbundle.zip
```

CI builds Linux and Windows, packages the artifact bundle, verifies all four ELF/COFF variants, and commits the prebuilt output back to `Artifacts/OpenSSL.artifactbundle` with `[skip ci]` to avoid recursive triggers. `swift package experimental-audit-binary-artifact` is enforced as a quality gate (the LLVM objdump toolchain issue in `swift:6.3-jammy` is resolved).

### Repository Layout

```
Frameworks/OpenSSL.xcframework       Upstream 3.6.5000 release (OpenSSL 3.6.5)
Artifacts/OpenSSL.artifactbundle     SE-0482 artifacts (info.json + headers + libraries)
Sources/OpenSSLCHeaders              Apple -I header tree with lowercase openssl/ includes
config/, scripts/build.sh,
scripts/create-frameworks.sh,
Project.swift, support/, shim/       Upstream Apple build system (fixed to 3.6.5)
scripts/download-source.sh           Downloads and verifies openssl-3.6.5.tar.gz (SHA256)
scripts/build-linux.sh               Builds and merges Linux x86_64 / aarch64 static libraries
scripts/build-windows.ps1            Builds and merges Windows x64 / arm64 (MSVC) static libraries
scripts/merge_configuration.py       Merges platform configuration.h with conditional compilation guards
scripts/package-artifactbundle.sh    Packages Configure-generated headers and staged static libraries
scripts/package-release-assets.sh    Verifies and reuses the upstream XCFramework zip; generates checksums.txt
scripts/generate-apple-headers.py    Derives Sources/OpenSSLCHeaders/include/openssl from the XCFramework
scripts/verify-artifactbundle.py     Verifies ELF / COFF architectures for all four variants
.github/workflows/build.yml          CI: builds, verifies, commits prebuilt bundle, publishes Release
```

## License

Licensing for OpenSSL and the upstream packaging scripts is available in [LICENSE.txt](LICENSE.txt).
