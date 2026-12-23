# OpenSSL 3.6.5 for Swift (Apple / Linux / Windows)

基于上游 [krzyzanowskim/OpenSSL](https://github.com/krzyzanowskim/OpenSSL) 改造的 Swift Package Manager 分发包，统一使用 **OpenSSL 3.6.5**：

| 平台 | 分发方式 | 二进制 |
|---|---|---|
| iOS / macOS / Catalyst / tvOS / visionOS / watchOS | 上游 `OpenSSL.xcframework` | `Frameworks/OpenSSL.xcframework` |
| Linux (x86_64, aarch64) | [SE-0482](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0482-swiftpm-static-library-binary-target-non-apple-platforms.md) `staticLibrary` artifact bundle | `Artifacts/OpenSSL.artifactbundle` |
| Windows (x64, arm64, MSVC) | SE-0482 `staticLibrary` artifact bundle | `Artifacts/OpenSSL.artifactbundle` |

两个二进制目标暴露**同一个 C 模块 `OpenSSL`**，因此业务代码无需按平台区分：

```swift
import OpenSSL

print(OPENSSL_VERSION_TEXT) // OpenSSL 3.6.5 29 Sep 2026
let ctx = SSL_CTX_new(TLS_method())
```

C / Objective-C 目标同样可以 `#include <OpenSSL/ssl.h>`（与上游 Apple framework 的头文件布局一致，包含 `shim.h` 兼容层）。

## 集成

Swift 6.2+（Linux/Windows 的 SE-0482 要求 Swift 6.2 及以上；Apple 平台沿用上游的最低部署版本）。

```swift
dependencies: [
    .package(url: "https://github.com/MartinLau7/OpenSSL-SPM.git", from: "3.6.5000")
],
targets: [
    .target(name: "MyTarget", dependencies: [
        .product(name: "OpenSSL", package: "OpenSSL-SPM")
    ])
]
```

本地验证示例：

```bash
swift build --disable-sandbox --package-path Integration-Examples/SwiftPM
```

## 目录结构

```
Frameworks/OpenSSL.xcframework       上游 3.6.5000 发布包（OpenSSL 3.6.5）
Artifacts/OpenSSL.artifactbundle     SE-0482 产物（info.json + include + lib）
config/, scripts/build.sh,
scripts/create-frameworks.sh,
Project.swift, support/, shim/       上游 Apple 构建体系（版本固定为 3.6.5）
scripts/download-source.sh           下载并校验 openssl-3.6.5.tar.gz (SHA256)
scripts/build-linux.sh               Linux x86_64 / aarch64 静态库构建与合并
scripts/build-windows.ps1            Windows x64 / arm64 (MSVC) 静态库构建与合并
scripts/merge_configuration.py       合并各平台 configuration.h（条件编译保护）
scripts/package-artifactbundle.sh    由 Configure 生成的头文件与已暂存静态库打包 artifact bundle
scripts/verify-artifactbundle.py     校验四个变体的 ELF / COFF 目标架构
.github/workflows/build.yml          CI：构建四大平台静态库、校验并回写预编译 bundle
```

## 从源码重建

### Apple

沿用上游流程（需 macOS + Xcode + Tuist + Apple Distribution 签名身份）：

```bash
make SIGNING_IDENTITY="Apple Distribution: ..."   # project + build + frameworks
```

### Linux（x86_64 + aarch64）

在 Linux 上直接运行，或在 macOS 通过 Swift 官方镜像构建：

```bash
make linux
# 或：docker run --rm -v "$PWD:/work" -w /work swift:6.2-jammy ./scripts/build-linux.sh
```

产物写入 `build/staging/linux/<triple>/libOpenSSL.a`。脚本会把 `libcrypto.a` 与 `libssl.a` 合并为 SE-0482 要求的单个静态库，并校验源码包 SHA256。

### Windows（x64 + arm64）

在 Visual Studio Developer Prompt / GitHub Windows Runner 上运行（需 MSVC、Strawberry Perl、NASM）：

```powershell
.\scripts\build-windows.ps1 -Arch x64
.\scripts\build-windows.ps1 -Arch arm64
```

产物写入 `build/staging/windows/<triple>/OpenSSL.lib`（通过 `lib.exe` 合并，遵循 MSVC 静态库命名）。

### 打包与校验

```bash
make bundle
# 输出 Artifacts/OpenSSL.artifactbundle.zip 及 SHA256 checksum
swift package experimental-audit-binary-artifact Artifacts/OpenSSL.artifactbundle.zip
```

CI 会自动完成 Linux + Windows 构建、打包与四变体 ELF/COFF 架构校验，并将生成的预编译产物回写到 `Artifacts/OpenSSL.artifactbundle`（`[skip ci]` 避免递归触发）。`swift package experimental-audit-binary-artifact` 作为参考步骤执行：SwiftPM 6.2 在 x86_64 `swift:6.2-jammy` 镜像中存在 `Unable to run llvm-objdump` 的工具链缺陷（最小静态库亦复现），因此该步骤为 `continue-on-error`，在 aarch64 环境下可正常完成符号审计。发布时把 `Artifacts/OpenSSL.artifactbundle.zip` 的 checksum 填入 `.binaryTarget(url:checksum:)` 即可切换到远程分发。当前仓库使用本地 `path` 以便离线开发与测试。

## 已知限制

- **Windows 工具链版本**：CI 在 `windows-2022`（MSVC + NASM 2.16.03）上构建并合并 x64 / arm64 静态库 `OpenSSL.lib`，并在 GitHub Actions 上用 Swift 6.4.4 完成 `import OpenSSL` 到运行示例的端到端验证。Windows 客户端需使用 **Swift 6.3 或更高版本**：SwiftPM 6.2 对 Windows 静态库存在命名缺陷（要求 `lib` 前缀却按 `-lOpenSSL → OpenSSL.lib` 查找），该问题在 SwiftPM 6.3 修复（支持原生 `OpenSSL.lib`）；Apple 与 Linux 从 Swift 6.2 起可用。
- **Windows 系统库**：SE-0482 的 artifact bundle 清单不支持声明传递链接依赖，因此包内 `OpenSSLSystemLibraries` 库目标通过条件 `linkerSettings` 自动为 Windows 客户端链接 `advapi32 / crypt32 / gdi32 / user32 / ws2_32`（MSVC CRT 与 kernel32 由工具链默认提供）。Linux 下以 glibc 2.35 (`ubuntu-22.04`) 构建，`dlopen`/`pthread` 已并入 libc，可通过 SwiftPM 符号审计。
- **上游 3.6 分支已 EOL**：OpenSSL 3.6 系列于 2026-11-01 停止支持；版本按需求固定为 3.6.5，生产环境建议评估迁移至 3.5.x LTS 或 4.x。
- `Package.swift` 按宿主平台编译清单：Apple 宿主把 `OpenSSL.xcframework` 与 SE-0482 bundle 一并纳入 `OpenSSL` product；Linux/Windows 宿主只纳入 SE-0482 bundle，避免 SwiftPM 6.3+ 因 XCFramework 缺少当前平台 slice 而报错。所有平台对外仍是同一个 `OpenSSL` product 与 `import OpenSSL` 模块。

## 许可

OpenSSL 与上游打包脚本的许可见 [LICENSE.txt](LICENSE.txt)。
