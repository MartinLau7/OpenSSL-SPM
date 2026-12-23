# Build static OpenSSL 3.6.5 for Windows (x64 / arm64) and stage it for
# SE-0482 artifact bundle packaging.
#
# Requires: Visual Studio 2022 (MSVC + Windows SDK), Strawberry Perl, NASM.
# Run from a PowerShell prompt:  .\scripts\build-windows.ps1 -Arch x64
param(
    [ValidateSet("x64", "arm64")]
    [string]$Arch = "x64",
    [string]$OpenSSLVersion = "3.6.5"
)

$ErrorActionPreference = "Stop"
$ExpectedSha256 = "a2157c2830efdec3788939b00c9b0638306d3f0bbb76dc4832ee503bb397df98"
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$RootDir = Split-Path -Parent $ScriptDir
$CacheDir = Join-Path $RootDir "build\cache"
$WorkDir = Join-Path $RootDir "build\windows"
$Tarball = Join-Path $CacheDir "openssl-$OpenSSLVersion.tar.gz"

New-Item -ItemType Directory -Force -Path $CacheDir, $WorkDir | Out-Null

if (-not (Test-Path $Tarball)) {
    $Url = "https://github.com/openssl/openssl/releases/download/openssl-$OpenSSLVersion/openssl-$OpenSSLVersion.tar.gz"
    Write-Host "Downloading $Url"
    Invoke-WebRequest -Uri $Url -OutFile $Tarball
}
$Actual = (Get-FileHash -Algorithm SHA256 -Path $Tarball).Hash.ToLowerInvariant()
if ($Actual -ne $ExpectedSha256) {
    throw "SHA256 mismatch for $Tarball`: expected $ExpectedSha256, got $Actual"
}

# Locate Visual Studio via vswhere and import the appropriate cross toolchain environment.
$Vswhere = Join-Path ${env:ProgramFiles(x86)} "Microsoft Visual Studio\Installer\vswhere.exe"
$VsInstall = & $Vswhere -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath
if (-not $VsInstall) { throw "Visual Studio with MSVC toolchain not found" }
$Vcvars = Join-Path $VsInstall "VC\Auxiliary\Build\vcvarsall.bat"
$VcvarsArch = if ($Arch -eq "arm64") { "x64_arm64" } else { "x64" }
$EnvDump = & cmd.exe /c "`"$Vcvars`" $VcvarsArch >nul 2>&1 && set"
if ($LASTEXITCODE -ne 0) { throw "Failed to initialize MSVC environment ($Vcvars $VcvarsArch)" }
foreach ($line in $EnvDump) {
    if ($line -match "^([^=]+)=(.*)$") {
        [Environment]::SetEnvironmentVariable($Matches[1], $Matches[2], "Process")
    }
}

$Triple = if ($Arch -eq "arm64") { "aarch64-unknown-windows-msvc" } else { "x86_64-unknown-windows-msvc" }
$Target = if ($Arch -eq "arm64") { "VC-WIN64-ARM" } else { "VC-WIN64A" }
$SrcDir = Join-Path $WorkDir "src-$Triple"
$Prefix = Join-Path $WorkDir "prefix-$Triple"
$Stage = Join-Path $RootDir "build\staging\windows\$Triple"

foreach ($dir in @($SrcDir, $Prefix, $Stage)) {
    if (Test-Path $dir) { Remove-Item -Recurse -Force $dir }
    New-Item -ItemType Directory -Force -Path $dir | Out-Null
}

tar -xzf $Tarball -C $SrcDir --strip-components=1
if ($LASTEXITCODE -ne 0) { throw "Failed to extract $Tarball" }

Push-Location $SrcDir
try {
    Write-Host "Configuring OpenSSL $OpenSSLVersion for $Target"
    perl Configure $Target no-shared no-tests no-docs no-engine "--prefix=$Prefix" "--openssldir=$Prefix\ssl"
    if ($LASTEXITCODE -ne 0) { throw "Configure failed" }
    nmake /nologo build_sw
    if ($LASTEXITCODE -ne 0) { throw "nmake build_sw failed" }
    nmake /nologo install_sw
    if ($LASTEXITCODE -ne 0) { throw "nmake install_sw failed" }
}
finally { Pop-Location }

# SE-0482 declares a single static library per variant. SwiftPM 6.2 requires
# static library filenames to be prefixed with "lib" on all platforms.
$OutLib = Join-Path $Stage "libOpenSSL.lib"
& lib.exe /nologo "/OUT:$OutLib" (Join-Path $Prefix "lib\libcrypto.lib") (Join-Path $Prefix "lib\libssl.lib")
if ($LASTEXITCODE -ne 0) { throw "lib.exe merge failed" }

Copy-Item (Join-Path $SrcDir "include\openssl\configuration.h") (Join-Path $Stage "configuration.h") -Force
$HeaderStage = Join-Path $RootDir "build\staging\headers"
New-Item -ItemType Directory -Force -Path $HeaderStage | Out-Null
Copy-Item (Join-Path $SrcDir "include\openssl\*.h") $HeaderStage -Force
Write-Host "Staged $OutLib"
