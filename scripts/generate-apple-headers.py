#!/usr/bin/env python3
"""Generate lowercase `openssl/` headers for Apple SwiftPM consumers.

The upstream Apple XCFramework keeps its framework name and Header layout
(`<OpenSSL/...>`), so SwiftPM's `-F` search path alone cannot resolve
`#include <openssl/...>` on case-sensitive filesystems. This script derives a
pure `-I` header tree from the XCFramework headers:

  - Copies all 144 headers into Sources/OpenSSLCHeaders/include/openssl/ and
    rewrites `#include <OpenSSL/...>` to `#include <openssl/...>`.
  - Merges the per-platform Apple `configuration.h` (5 variants) and
    `opensslconf.h` (3 variants) behind TargetConditionals guards.
  - Emits a modulemap for the C target and an empty placeholder source.

Run after updating Frameworks/OpenSSL.xcframework to keep the Apple header
search path in sync with the packaged binaries.
"""

import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parent.parent
XCFramework = ROOT / "Frameworks" / "OpenSSL.xcframework"
OUT = ROOT / "Sources" / "OpenSSLCHeaders"
INCLUDE = OUT / "include"
HEADERS = INCLUDE / "openssl"
UPPER_INCLUDE = re.compile(r'(#\s*include\s*[<"])OpenSSL/')

MACOS = XCFramework / "macos-arm64_x86_64" / "OpenSSL.framework" / "Versions" / "A" / "Headers"
IOS = XCFramework / "ios-arm64" / "OpenSSL.framework" / "Headers"
TVOS = XCFramework / "tvos-arm64" / "OpenSSL.framework" / "Headers"
WATCHOS = XCFramework / "watchos-arm64_arm64_32_armv7k" / "OpenSSL.framework" / "Headers"
XROS = XCFramework / "xros-arm64" / "OpenSSL.framework" / "Headers"


def lowercase(text: str) -> str:
    return UPPER_INCLUDE.sub(r"\1openssl/", text)


def merged_variant(path: pathlib.Path, guard: str) -> str:
    body = lowercase(path.read_text(encoding="utf-8", errors="surrogateescape")).rstrip()
    return f"{guard}\n{body}\n"


def main() -> None:
    if not MACOS.is_dir():
        raise SystemExit("Apple XCFramework not found at Frameworks/OpenSSL.xcframework")

    HEADERS.mkdir(parents=True, exist_ok=True)
    for path in sorted(MACOS.glob("*.h")):
        (HEADERS / path.name).write_text(
            lowercase(path.read_text(encoding="utf-8", errors="surrogateescape")),
            encoding="utf-8",
            errors="surrogateescape",
        )

    # configuration.h differs across Apple platforms (OPENSSL_SYS_*, RC4_INT).
    config_guard = '#include <TargetConditionals.h>\n\n'
    config_guard += merged_variant(
        MACOS / "configuration.h",
        "#if defined(TARGET_OS_MACCATALYST) && TARGET_OS_MACCATALYST \\\n"
        "    || defined(TARGET_OS_OSX) && TARGET_OS_OSX",
    )
    config_guard += merged_variant(
        WATCHOS / "configuration.h",
        "#elif defined(TARGET_OS_WATCH) && TARGET_OS_WATCH",
    )
    config_guard += merged_variant(
        TVOS / "configuration.h",
        "#elif defined(TARGET_OS_TV) && TARGET_OS_TV",
    )
    config_guard += merged_variant(
        XROS / "configuration.h",
        "#elif defined(TARGET_OS_VISION) && TARGET_OS_VISION",
    )
    config_guard += merged_variant(
        IOS / "configuration.h",
        "#else /* iOS */",
    )
    config_guard += "#endif /* Apple configuration.h */\n"
    (HEADERS / "configuration.h").write_text(config_guard, encoding="utf-8")

    # opensslconf.h has 3 Apple variants: watchOS device, macOS/simulators,
    # and iOS/tvOS/xrOS devices.
    conf = merged_variant(
        WATCHOS / "opensslconf.h",
        "#if defined(TARGET_OS_WATCH) && TARGET_OS_WATCH \\\n"
        "    && !(defined(TARGET_OS_SIMULATOR) && TARGET_OS_SIMULATOR)",
    )
    conf += merged_variant(
        MACOS / "opensslconf.h",
        "#elif defined(TARGET_OS_OSX) && TARGET_OS_OSX \\\n"
        "    || defined(TARGET_OS_MACCATALYST) && TARGET_OS_MACCATALYST \\\n"
        "    || defined(TARGET_OS_SIMULATOR) && TARGET_OS_SIMULATOR",
    )
    conf += merged_variant(
        IOS / "opensslconf.h",
        "#else /* iOS / tvOS / xrOS device */",
    )
    conf += "#endif /* Apple opensslconf.h */\n"
    (HEADERS / "opensslconf.h").write_text(
        '#include <TargetConditionals.h>\n\n' + conf, encoding="utf-8"
    )

    (INCLUDE / "module.modulemap").write_text(
        'module OpenSSLCHeaders {\n'
        '    umbrella header "openssl/OpenSSL.h"\n'
        '    export *\n'
        '\n'
        '    module * { export * }\n'
        '}\n',
        encoding="utf-8",
    )
    (OUT / "placeholder.c").write_text(
        "/* Empty translation unit: carries the lowercase openssl/ header search path. */\n",
        encoding="utf-8",
    )

    count = len(list(HEADERS.glob("*.h")))
    print(f"Generated {count} lowercase headers in {HEADERS}")


if __name__ == "__main__":
    main()
