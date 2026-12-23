# OpenSSL 3.6.5 for Swift

**語言：** [English](README.md) | 繁體中文

基於上游 [krzyzanowskim/OpenSSL](https://github.com/krzyzanowskim/OpenSSL) 改造的 Swift Package Manager 發行包，將 **OpenSSL 3.6.5** 帶到 Apple、Linux 與 Windows，所有平台共用同一個 `OpenSSL` product。

## 特色

- **全平台統一版本** — 各平台皆為 OpenSSL 3.6.5，對外暴露同一個 C 模組 `OpenSSL`。
- **Apple** — 上游 `OpenSSL.xcframework`，支援 iOS、macOS、Catalyst、tvOS、visionOS、watchOS。
- **Linux 與 Windows** — 採用 [SE-0482](https://github.com/swiftlang/swift-evolution/blob/main/proposals/0482-swiftpm-static-library-binary-target-non-apple-platforms.md) `staticLibrary` artifact bundle，支援 Linux（x86_64、aarch64）與 Windows（x64、arm64，MSVC）。
- **單一匯入方式** — 所有平台 Swift 皆使用 `import OpenSSL`；Apple、Linux 與 Windows 的 C / Objective-C 標頭統一使用小寫 `#include <openssl/...>`（含 `shim.h` 相容層），不受檔案系統大小寫敏感度影響。
- **自動連結系統庫** — Windows 所需的系統庫由套件自動連結，使用端無須額外設定 linker flags。

## 環境需求

| 項目 | 需求 |
| --- | --- |
| Swift | 6.3 或以上（`swift-tools-version: 6.3`） |
| iOS / tvOS | 15.0+ |
| macOS | 12.0+ |
| watchOS | 9.0+ |
| visionOS | 1.3+ |
| Linux | glibc 2.35（Ubuntu 22.04），x86_64 / aarch64 |
| Windows | MSVC，x64 / arm64 |

## 安裝

在 `Package.swift` 中加入套件依賴：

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

在 Xcode 中可透過 **File → Add Package Dependencies…** 輸入儲存庫網址，並選擇 `3.6.5001` 版本的發行標籤。

## 使用方式

```swift
import OpenSSL

print(OPENSSL_VERSION_TEXT) // OpenSSL 3.6.5 29 Sep 2026
let ctx = SSL_CTX_new(TLS_method())
```

C / Objective-C 目標在所有平台皆使用相同的標準小寫標頭路徑：

```c
#include <openssl/ssl.h>
```

Apple 端保留未修改的上游 `OpenSSL.xcframework`，並由套件的 `OpenSSLCHeaders` 目標提供 `-I` 標頭搜尋路徑（含小寫 `openssl/` 標頭），因此不依賴 macOS 不區分大小寫的檔案系統比對。若直接將 `OpenSSL.xcframework.zip` 作為獨立 `.binaryTarget(url:checksum:)` 引入，則須改用其 framework 風格的 `<OpenSSL/ssl.h>`。

建置並執行內附的整合範例：

```bash
swift build --disable-sandbox --package-path Integration-Examples/SwiftPM
Integration-Examples/SwiftPM/.build/debug/Example
```

## 支援平台與二進位產物

| 平台 | 分發方式 | 產物 |
| --- | --- | --- |
| iOS / macOS / Catalyst / tvOS / visionOS / watchOS | 上游 `OpenSSL.xcframework` | `Frameworks/OpenSSL.xcframework` |
| Linux (x86_64, aarch64) | SE-0482 `staticLibrary` artifact bundle | `Artifacts/OpenSSL.artifactbundle` |
| Windows (x64, arm64, MSVC) | SE-0482 `staticLibrary` artifact bundle | `Artifacts/OpenSSL.artifactbundle` |

`Package.swift` 會依宿主平台條件編譯：Apple 宿主在 `OpenSSL` product 中同時包含 `OpenSSL.xcframework` 與 SE-0482 bundle；Linux / Windows 宿主只包含 SE-0482 bundle，避免 SwiftPM 6.3+ 因 XCFramework 缺少目前平台 slice 而報錯。所有平台對外仍是同一個 `OpenSSL` product 與 `import OpenSSL` 模組。

## Release 發行資產

CI 會將歸檔發布至正式 GitHub Release [`3.6.5001`](https://github.com/MartinLau7/OpenSSL-SPM/releases/tag/3.6.5001)（標記為 latest、非 prerelease）；[`3.6.5000`](https://github.com/MartinLau7/OpenSSL-SPM/releases/tag/3.6.5000) 保留為最初與上游對齊的發行版本：

| 資產 | 用途 |
| --- | --- |
| `OpenSSL.xcframework.zip` | Apple 平台 XCFramework，與上游 `krzyzanowskim/OpenSSL` 3.6.5000 發行資產**逐位元組一致**（含 `_CodeSignature`，SHA256 `f50188506490c643715489217d32e458d06cee5579399ff616f0ce2038169fea`） |
| `OpenSSL.artifactbundle.zip` | Linux / Windows 的 SE-0482 靜態庫 bundle |
| `checksums.txt` | 上述兩個 zip 的 `swift package compute-checksum` 結果 |

推送 `main`、手動觸發 `workflow_dispatch`，或推送 `3.6.5000*` tag 時，CI 會更新最新 Release 的資產與說明；上游 XCFramework Zip 採直接下載並校驗的方式，不重新打包。

下游專案也可直接宣告遠端二進位目標（checksum 請取自該 Release 的 `checksums.txt`）：

```swift
.binaryTarget(
    name: "OpenSSLCrossPlatform",
    url: "https://github.com/MartinLau7/OpenSSL-SPM/releases/download/3.6.5001/OpenSSL.artifactbundle.zip",
    checksum: "<從 checksums.txt 取得>"
)
```

Apple 宿主請改用同一 Release 下的 `OpenSSL.xcframework.zip`（checksum 與上游相同；單獨引入時標頭為 `<OpenSSL/...>`，透過本套件依賴則另提供小寫 `<openssl/...>`）。本儲存庫自身的 `Package.swift` 仍使用本地 `path` 目標，方便離線開發與測試。bundle 以固定時間戳封裝，內容不變時 checksum 保持穩定；若靜態庫重新編譯，Release 與 `checksums.txt` 會一併更新。

## 注意事項與已知限制

> **Apple 動態框架：** 上游 `OpenSSL.xcframework` 為動態 framework。直接以 `.binaryTarget(url:checksum:)` 引入時，SwiftPM 不會自動為可執行目標注入 `@loader_path` 執行時搜尋路徑；macOS 命令列目標需加入 `linkerSettings: [.unsafeFlags(["-Xlinker", "-rpath", "-Xlinker", "@loader_path"])]`，或在 App target 中嵌入 framework。透過本套件的 SwiftPM 依賴（本地 `path`，如上方安裝方式）則無須此設定。

- **工具鏈版本：** 全平台皆需 **Swift 6.3 或以上**，CI Linux/package 作業使用 `swift:6.3-jammy`。SwiftPM 6.2 對 Windows 靜態庫存在命名缺陷（要求 `lib` 字首，卻仍按 `-lOpenSSL → OpenSSL.lib` 查詢），已由 SwiftPM 6.3 原生支援 `OpenSSL.lib` 修復。CI 在 `windows-2022`（MSVC + NASM 2.16.03）上建置並合併 x64 / arm64 的 `OpenSSL.lib`，再以 Swift 6.4.4 完成 `import OpenSSL` 端到端驗證。
- **Windows 系統庫：** SE-0482 artifact bundle 清單不支援宣告傳遞連結依賴，因此 `OpenSSLSystemLibraries` 庫目標透過條件 `linkerSettings` 為 Windows 使用端自動連結 `advapi32`、`crypt32`、`gdi32`、`user32`、`ws2_32`；MSVC CRT 與 `kernel32` 由工具鏈提供。
- **Linux 基底：** 靜態庫以 glibc 2.35（`ubuntu-22.04`）建置，`dlopen` 與 `pthread` 已包含在 libc 中，可透過 SwiftPM 符號審計驗證。
- **上游 3.6 分支已 EOL：** OpenSSL 3.6 系列於 2026-11-01 停止支援；本套件依需求固定於 3.6.5，正式環境建議評估遷移至 3.5.x LTS 或 4.x。

## 從原始碼建置

### Apple

沿用上游流程（需 macOS、Xcode、Tuist 與 Apple Distribution 簽名身份）：

```bash
make SIGNING_IDENTITY="Apple Distribution: ..."   # project + build + frameworks
```

### Linux（x86_64 + aarch64）

在 Linux 上直接執行，或在 macOS 透過 Swift 官方映像檔建置：

```bash
make linux
# 或：docker run --rm -v "$PWD:/work" -w /work swift:6.3-jammy ./scripts/build-linux.sh
```

產物寫入 `build/staging/linux/<triple>/libOpenSSL.a`。腳本會將 `libcrypto.a` 與 `libssl.a` 合併為 SE-0482 要求的單一靜態庫，並校驗原始碼包 SHA256。

### Windows（x64 + arm64）

在 Visual Studio Developer Prompt 或 GitHub Windows Runner 上執行（需 MSVC、Strawberry Perl、NASM）：

```powershell
.\scripts\build-windows.ps1 -Arch x64
.\scripts\build-windows.ps1 -Arch arm64
```

產物寫入 `build/staging/windows/<triple>/OpenSSL.lib`（透過 `lib.exe` 合併，遵循 MSVC 靜態庫命名慣例）。

### 封裝與驗證

```bash
make bundle
# 輸出 Artifacts/OpenSSL.artifactbundle.zip 及其 SHA256 checksum
swift package experimental-audit-binary-artifact Artifacts/OpenSSL.artifactbundle.zip
```

CI 會建置 Linux 與 Windows、封裝 artifact bundle、驗證四個 ELF/COFF 變體，並將預先建置產物回寫至 `Artifacts/OpenSSL.artifactbundle`（使用 `[skip ci]` 避免遞迴觸發）。`swift package experimental-audit-binary-artifact` 作為硬性品質門禁（`swift:6.3-jammy` 中的 LLVM objdump 工具鏈問題已修復）。

### 目錄結構

```
Frameworks/OpenSSL.xcframework       上游 3.6.5000 發行包（OpenSSL 3.6.5）
Artifacts/OpenSSL.artifactbundle     SE-0482 產物（info.json + headers + libraries）
Sources/OpenSSLCHeaders              Apple -I 標頭樹（小寫 openssl/ 引入路徑）
config/, scripts/build.sh,
scripts/create-frameworks.sh,
Project.swift, support/, shim/       上游 Apple 建置體系（版本固定為 3.6.5）
scripts/download-source.sh           下載並校驗 openssl-3.6.5.tar.gz (SHA256)
scripts/build-linux.sh               建置並合併 Linux x86_64 / aarch64 靜態庫
scripts/build-windows.ps1            建置並合併 Windows x64 / arm64 (MSVC) 靜態庫
scripts/merge_configuration.py       以條件編譯保護合併各平台 configuration.h
scripts/package-artifactbundle.sh    封裝 Configure 生成的標頭檔與已暫存靜態庫
scripts/package-release-assets.sh    校驗並複用上游 XCFramework zip，生成 checksums.txt
scripts/generate-apple-headers.py    由 XCFramework 生成 Sources/OpenSSLCHeaders/include/openssl
scripts/verify-artifactbundle.py     驗證四個變體的 ELF / COFF 架構
.github/workflows/build.yml          CI：建置、驗證、回寫預先建置 bundle 並發布 Release
```

## 授權

OpenSSL 與上游打包腳本的授權條款請見 [LICENSE.txt](LICENSE.txt)。
