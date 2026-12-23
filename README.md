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

Swift 6.3+（`Package.swift` 使用 `swift-tools-version: 6.3`；Windows 的 SE-0482 静态库需要 SwiftPM 6.3 及以上；Apple 平台沿用上游的最低部署版本）。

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

## Release 自动发布

CI 构建成功后自动生成归档并发布到 GitHub Release：

| 资产 | 用途 |
| --- | --- |
| `OpenSSL.xcframework.zip` | Apple 平台的 XCFramework，与上游 `krzyzanowskim/OpenSSL` 3.6.5000 发布资产**逐字节一致** |
| `OpenSSL.artifactbundle.zip` | Linux / Windows 的 SE-0482 静态库 bundle（新增） |
| `checksums.txt` | 上述 zip 的 `swift package compute-checksum` 结果 |

- 发布标签与上游对齐为正式 Release `3.6.5000`（latest，非 prerelease），既可直接用 `.package(url: ..., from: "3.6.5000")` 引入，也可直接引用 Release 资产。
- 推送 `main` / 手动触发 `workflow_dispatch` / 推送 `3.6.5000*` tag 时，CI 自动更新该 Release 的资产与说明；`OpenSSL.xcframework.zip` 直接复用并校验上游原版（含 `_CodeSignature`，SHA256 `f50188506490c643715489217d32e458d06cee5579399ff616f0ce2038169fea`），不重新打包。

下游项目可直接添加远程二进制目标（checksum 以对应 Release 的 `checksums.txt` 为准）：

```swift
.binaryTarget(
    name: "OpenSSLCrossPlatform",
    url: "https://github.com/MartinLau7/OpenSSL-SPM/releases/download/3.6.5000/OpenSSL.artifactbundle.zip",
    checksum: "<从 checksums.txt 获取>"
)
```

Apple 宿主把 URL 换成同 Release 下的 `OpenSSL.xcframework.zip`（checksum 与上游相同）即可；本仓库的 `Package.swift` 仍使用本地 `path` 以便离线开发与测试。artifact bundle 归档使用固定时间戳生成，内容不变时 checksum 保持稳定；若静态库重新编译导致内容变化，Release 与 `checksums.txt` 会一起更新。

> Apple 注意：上游 `OpenSSL.xcframework` 为动态 framework。直接以 `.binaryTarget(url:checksum:)` 引入时，SwiftPM 不会给可执行目标自动注入 `@loader_path` 运行时搜索路径；macOS 命令行示例需为目标添加 `linkerSettings: [.unsafeFlags(["-Xlinker", "-rpath", "-Xlinker", "@loader_path"])]`，或在 App target 中嵌入 framework。通过本仓库的 SwiftPM 包依赖（本地 `path`）则无需此设置。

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
scripts/package-artifactbundle.sh    由 Configure 生成的头文件与已暂存静态库打包 artifact bundle 与 zip
scripts/package-release-assets.sh    校验并复用上游 XCFramework zip，生成 checksums.txt
scripts/verify-artifactbundle.py     校验四个变体的 ELF / COFF 目标架构
.github/workflows/build.yml          CI：构建四大平台静态库、校验、回写 bundle 并自动发布 Release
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
# 或：docker run --rm -v "$PWD:/work" -w /work swift:6.3-jammy ./scripts/build-linux.sh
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

CI 会自动完成 Linux + Windows 构建、打包与四变体 ELF/COFF 架构校验，将生成的预编译产物回写到 `Artifacts/OpenSSL.artifactbundle`（`[skip ci]` 避免递归触发），并把 `OpenSSL.artifactbundle.zip` / `OpenSSL.xcframework.zip` / `checksums.txt` 自动发布到 GitHub Release（详见下方「Release 自动发布」）。`swift package experimental-audit-binary-artifact` 作为硬性门禁执行（Swift 6.3 `swift:6.3-jammy` 中 `llvm-objdump` 工具链问题已修复）。当前仓库使用本地 `path` 以便离线开发与测试。

## 已知限制

- **工具链版本**：全平台统一要求 **Swift 6.3 或更高版本**（`swift-tools-version: 6.3`，CI Linux/package 作业使用 `swift:6.3-jammy`）。SwiftPM 6.2 对 Windows 静态库存在命名缺陷（要求 `lib` 前缀却按 `-lOpenSSL → OpenSSL.lib` 查找），该问题在 SwiftPM 6.3 修复（支持原生 `OpenSSL.lib`）。CI 在 `windows-2022`（MSVC + NASM 2.16.03）上构建并合并 x64 / arm64 静态库 `OpenSSL.lib`，并用 Swift 6.4.4 完成 `import OpenSSL` 到运行示例的端到端验证。
- **Windows 系统库**：SE-0482 的 artifact bundle 清单不支持声明传递链接依赖，因此包内 `OpenSSLSystemLibraries` 库目标通过条件 `linkerSettings` 自动为 Windows 客户端链接 `advapi32 / crypt32 / gdi32 / user32 / ws2_32`（MSVC CRT 与 kernel32 由工具链默认提供）。Linux 下以 glibc 2.35 (`ubuntu-22.04`) 构建，`dlopen`/`pthread` 已并入 libc，可通过 SwiftPM 符号审计。
- **上游 3.6 分支已 EOL**：OpenSSL 3.6 系列于 2026-11-01 停止支持；版本按需求固定为 3.6.5，生产环境建议评估迁移至 3.5.x LTS 或 4.x。
- `Package.swift` 按宿主平台编译清单：Apple 宿主把 `OpenSSL.xcframework` 与 SE-0482 bundle 一并纳入 `OpenSSL` product；Linux/Windows 宿主只纳入 SE-0482 bundle，避免 SwiftPM 6.3+ 因 XCFramework 缺少当前平台 slice 而报错。所有平台对外仍是同一个 `OpenSSL` product 与 `import OpenSSL` 模块。

## 许可

OpenSSL 与上游打包脚本的许可见 [LICENSE.txt](LICENSE.txt)。
