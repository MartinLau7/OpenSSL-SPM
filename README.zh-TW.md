# OpenSSL 3.6.5 for Swift (Apple / Linux / Windows)

**語言：** [English](README.md) | 繁體中文

基於上游 [krzyzanowskim/OpenSSL](https://github.com/krzyzanowskim/OpenSSL) 改造的 Swift Package Manager 分發包，統一使用 **OpenSSL 3.6.5**：

| 平臺 | 分發方式 | 二進位制 |
|---|---|---|
| iOS / macOS / Catalyst / tvOS / visionOS / watchOS | 上游 `OpenSSL.xcframework` | `Frameworks/OpenSSL.xcframework` |
| Linux (x86_64, aarch64) | [SE-0482](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0482-swiftpm-static-library-binary-target-non-apple-platforms.md) `staticLibrary` artifact bundle | `Artifacts/OpenSSL.artifactbundle` |
| Windows (x64, arm64, MSVC) | SE-0482 `staticLibrary` artifact bundle | `Artifacts/OpenSSL.artifactbundle` |

兩個二進位制目標暴露**同一個 C 模組 `OpenSSL`**，因此業務程式碼無需按平臺區分：

```swift
import OpenSSL

print(OPENSSL_VERSION_TEXT) // OpenSSL 3.6.5 29 Sep 2026
let ctx = SSL_CTX_new(TLS_method())
```

C / Objective-C 目標同樣可以 `#include <OpenSSL/ssl.h>`（與上游 Apple framework 的標頭檔案佈局一致，包含 `shim.h` 相容層）。

## 整合

Swift 6.3+（`Package.swift` 使用 `swift-tools-version: 6.3`；Windows 的 SE-0482 靜態庫需要 SwiftPM 6.3 及以上；Apple 平臺沿用上游的最低部署版本）。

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

本地驗證示例：

```bash
swift build --disable-sandbox --package-path Integration-Examples/SwiftPM
```

## Release 自動釋出

CI 構建成功後自動生成歸檔併發布到 GitHub Release：

| 資產 | 用途 |
| --- | --- |
| `OpenSSL.xcframework.zip` | Apple 平臺的 XCFramework，與上游 `krzyzanowskim/OpenSSL` 3.6.5000 釋出資產**逐位元組一致** |
| `OpenSSL.artifactbundle.zip` | Linux / Windows 的 SE-0482 靜態庫 bundle（新增） |
| `checksums.txt` | 上述 zip 的 `swift package compute-checksum` 結果 |

- 釋出標籤與上游對齊為正式 Release `3.6.5000`（latest，非 prerelease），既可直接用 `.package(url: ..., from: "3.6.5000")` 引入，也可直接引用 Release 資產。
- 推送 `main` / 手動觸發 `workflow_dispatch` / 推送 `3.6.5000*` tag 時，CI 自動更新該 Release 的資產與說明；`OpenSSL.xcframework.zip` 直接複用並校驗上游原版（含 `_CodeSignature`，SHA256 `f50188506490c643715489217d32e458d06cee5579399ff616f0ce2038169fea`），不重新打包。

下游專案可直接新增遠端二進位制目標（checksum 以對應 Release 的 `checksums.txt` 為準）：

```swift
.binaryTarget(
    name: "OpenSSLCrossPlatform",
    url: "https://github.com/MartinLau7/OpenSSL-SPM/releases/download/3.6.5000/OpenSSL.artifactbundle.zip",
    checksum: "<從 checksums.txt 獲取>"
)
```

Apple 宿主把 URL 換成同 Release 下的 `OpenSSL.xcframework.zip`（checksum 與上游相同）即可；本倉庫的 `Package.swift` 仍使用本地 `path` 以便離線開發與測試。artifact bundle 歸檔使用固定時間戳生成，內容不變時 checksum 保持穩定；若靜態庫重新編譯導致內容變化，Release 與 `checksums.txt` 會一起更新。

> Apple 注意：上游 `OpenSSL.xcframework` 為動態 framework。直接以 `.binaryTarget(url:checksum:)` 引入時，SwiftPM 不會給可執行目標自動注入 `@loader_path` 執行時搜尋路徑；macOS 命令列示例需為目標新增 `linkerSettings: [.unsafeFlags(["-Xlinker", "-rpath", "-Xlinker", "@loader_path"])]`，或在 App target 中嵌入 framework。透過本倉庫的 SwiftPM 包依賴（本地 `path`）則無需此設定。

## 目錄結構

```
Frameworks/OpenSSL.xcframework       上游 3.6.5000 釋出包（OpenSSL 3.6.5）
Artifacts/OpenSSL.artifactbundle     SE-0482 產物（info.json + include + lib）
config/, scripts/build.sh,
scripts/create-frameworks.sh,
Project.swift, support/, shim/       上游 Apple 構建體系（版本固定為 3.6.5）
scripts/download-source.sh           下載並校驗 openssl-3.6.5.tar.gz (SHA256)
scripts/build-linux.sh               Linux x86_64 / aarch64 靜態庫構建與合併
scripts/build-windows.ps1            Windows x64 / arm64 (MSVC) 靜態庫構建與合併
scripts/merge_configuration.py       合併各平臺 configuration.h（條件編譯保護）
scripts/package-artifactbundle.sh    由 Configure 生成的標頭檔案與已暫存靜態庫打包 artifact bundle 與 zip
scripts/package-release-assets.sh    校驗並複用上游 XCFramework zip，生成 checksums.txt
scripts/verify-artifactbundle.py     校驗四個變體的 ELF / COFF 目標架構
.github/workflows/build.yml          CI：構建四大平臺靜態庫、校驗、回寫 bundle 並自動釋出 Release
```

## 從原始碼重建

### Apple

沿用上游流程（需 macOS + Xcode + Tuist + Apple Distribution 簽名身份）：

```bash
make SIGNING_IDENTITY="Apple Distribution: ..."   # project + build + frameworks
```

### Linux（x86_64 + aarch64）

在 Linux 上直接執行，或在 macOS 透過 Swift 官方映象構建：

```bash
make linux
# 或：docker run --rm -v "$PWD:/work" -w /work swift:6.3-jammy ./scripts/build-linux.sh
```

產物寫入 `build/staging/linux/<triple>/libOpenSSL.a`。指令碼會把 `libcrypto.a` 與 `libssl.a` 合併為 SE-0482 要求的單個靜態庫，並校驗原始碼包 SHA256。

### Windows（x64 + arm64）

在 Visual Studio Developer Prompt / GitHub Windows Runner 上執行（需 MSVC、Strawberry Perl、NASM）：

```powershell
.\scripts\build-windows.ps1 -Arch x64
.\scripts\build-windows.ps1 -Arch arm64
```

產物寫入 `build/staging/windows/<triple>/OpenSSL.lib`（透過 `lib.exe` 合併，遵循 MSVC 靜態庫命名）。

### 打包與校驗

```bash
make bundle
# 輸出 Artifacts/OpenSSL.artifactbundle.zip 及 SHA256 checksum
swift package experimental-audit-binary-artifact Artifacts/OpenSSL.artifactbundle.zip
```

CI 會自動完成 Linux + Windows 構建、打包與四變體 ELF/COFF 架構校驗，將生成的預編譯產物回寫到 `Artifacts/OpenSSL.artifactbundle`（`[skip ci]` 避免遞迴觸發），並把 `OpenSSL.artifactbundle.zip` / `OpenSSL.xcframework.zip` / `checksums.txt` 自動釋出到 GitHub Release（詳見下方「Release 自動釋出」）。`swift package experimental-audit-binary-artifact` 作為硬性門禁執行（Swift 6.3 `swift:6.3-jammy` 中 `llvm-objdump` 工具鏈問題已修復）。當前倉庫使用本地 `path` 以便離線開發與測試。

## 已知限制

- **工具鏈版本**：全平臺統一要求 **Swift 6.3 或更高版本**（`swift-tools-version: 6.3`，CI Linux/package 作業使用 `swift:6.3-jammy`）。SwiftPM 6.2 對 Windows 靜態庫存在命名缺陷（要求 `lib` 字首卻按 `-lOpenSSL → OpenSSL.lib` 查詢），該問題在 SwiftPM 6.3 修復（支援原生 `OpenSSL.lib`）。CI 在 `windows-2022`（MSVC + NASM 2.16.03）上構建併合並 x64 / arm64 靜態庫 `OpenSSL.lib`，並用 Swift 6.4.4 完成 `import OpenSSL` 到執行示例的端到端驗證。
- **Windows 系統庫**：SE-0482 的 artifact bundle 清單不支援宣告傳遞連結依賴，因此包內 `OpenSSLSystemLibraries` 庫目標透過條件 `linkerSettings` 自動為 Windows 客戶端連結 `advapi32 / crypt32 / gdi32 / user32 / ws2_32`（MSVC CRT 與 kernel32 由工具鏈預設提供）。Linux 下以 glibc 2.35 (`ubuntu-22.04`) 構建，`dlopen`/`pthread` 已併入 libc，可透過 SwiftPM 符號審計。
- **上游 3.6 分支已 EOL**：OpenSSL 3.6 系列於 2026-11-01 停止支援；版本按需求固定為 3.6.5，生產環境建議評估遷移至 3.5.x LTS 或 4.x。
- `Package.swift` 按宿主平臺編譯清單：Apple 宿主把 `OpenSSL.xcframework` 與 SE-0482 bundle 一併納入 `OpenSSL` product；Linux/Windows 宿主只納入 SE-0482 bundle，避免 SwiftPM 6.3+ 因 XCFramework 缺少當前平臺 slice 而報錯。所有平臺對外仍是同一個 `OpenSSL` product 與 `import OpenSSL` 模組。

## 許可

OpenSSL 與上游打包指令碼的許可見 [LICENSE.txt](LICENSE.txt)。
