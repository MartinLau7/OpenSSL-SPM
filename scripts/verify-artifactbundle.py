#!/usr/bin/env python3
"""Verify every SE-0482 staticLibrary variant has the expected object machine type."""

import json
import pathlib
import struct
import sys

EXPECTED = {
    "x86_64-unknown-linux-gnu": (0x3E, "ELF x86_64"),
    "aarch64-unknown-linux-gnu": (0xB7, "ELF aarch64"),
    "x86_64-unknown-windows-msvc": (0x8664, "COFF x64"),
    "aarch64-unknown-windows-msvc": (0xAA64, "COFF arm64"),
}
COFF_MACHINES = {0x8664, 0xAA64, 0x014C}


def archive_members(data):
    if not data.startswith(b"!<arch>\n"):
        return
    pos = 8
    while pos + 60 <= len(data):
        hdr = data[pos:pos + 60]
        if hdr[58:60] != b"`\n":
            return
        try:
            size = int(hdr[48:58].decode("ascii").strip())
        except ValueError:
            return
        body = data[pos + 60:pos + 60 + size]
        yield hdr[:16].decode("ascii", "replace").strip(), body
        pos += 60 + size + (size % 2)


def detect_machine(data):
    if data[:4] == b"\x7fELF":
        return struct.unpack_from("<H", data, 18)[0]
    for name, body in archive_members(data):
        if name.startswith("#1/"):
            # BSD/MSVC long-name member: name length prefix, then the object itself.
            try:
                name_len = int(name[3:])
            except ValueError:
                continue
            body = body[name_len:]
        elif name in ("/", "//") or name.startswith("/SYM64/"):
            # GNU symbol table or long-name table ("/<offset>" references are objects).
            continue
        if body[:4] == b"\x7fELF":
            return struct.unpack_from("<H", body, 18)[0]
        if len(body) >= 20:
            machine = struct.unpack_from("<H", body, 0)[0]
            if machine in COFF_MACHINES:
                return machine
    return None


def main():
    root = pathlib.Path(sys.argv[1] if len(sys.argv) > 1 else "Artifacts/OpenSSL.artifactbundle")
    info = json.loads((root / "info.json").read_text())
    ok = True
    for variant in info["artifacts"]["OpenSSL"]["variants"]:
        triple = variant["supportedTriples"][0]
        path = root / variant["path"]
        if not path.is_file():
            print(f"MISSING {triple}: {path}", file=sys.stderr)
            ok = False
            continue
        machine = detect_machine(path.read_bytes())
        want, label = EXPECTED.get(triple, (None, "unknown"))
        if machine != want:
            print(f"FAIL {triple}: {label}, machine {machine and hex(machine)}, expected {want and hex(want)}",
                  file=sys.stderr)
            ok = False
        else:
            print(f"OK {triple}: {label} ({path.stat().st_size} bytes)")
    return 0 if ok else 1


if __name__ == "__main__":
    sys.exit(main())
