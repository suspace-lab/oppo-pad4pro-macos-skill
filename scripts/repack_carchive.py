#!/usr/bin/env python3
"""Replace files inside a PyInstaller one-file CArchive without rebuilding the bootloader."""

from __future__ import annotations

import argparse
import hashlib
import struct
import sys
import zlib
from dataclasses import dataclass
from pathlib import Path

MAGIC = b"MEI\x0c\x0b\x0a\x0b\x0e"
COOKIE_FMT = "!8sIIII64s"
COOKIE_SIZE = struct.calcsize(COOKIE_FMT)
TOC_HEAD_FMT = "!iIIIBc"
TOC_HEAD_SIZE = struct.calcsize(TOC_HEAD_FMT)


@dataclass
class Entry:
    order: int
    name: str
    name_raw: bytes
    type_code: bytes
    compressed: bool
    pos: int
    comp_size: int
    raw_size: int
    data: bytes
    new_data: bytes | None = None


def parse(path: Path):
    blob = path.read_bytes()
    cookie_pos = blob.rfind(MAGIC)
    if cookie_pos < 0 or len(blob) - cookie_pos != COOKIE_SIZE:
        raise SystemExit("not a one-file PyInstaller archive (cookie missing/not at EOF)")
    magic, pkg_len, toc_off, toc_len, pyver, pylib = struct.unpack_from(
        COOKIE_FMT, blob, cookie_pos
    )
    start = cookie_pos - pkg_len + COOKIE_SIZE
    if start < 0 or toc_off + toc_len + COOKIE_SIZE != pkg_len:
        raise SystemExit("unexpected archive layout")
    entries = []
    off = start + toc_off
    toc_end = off + toc_len
    order = 0
    while off < toc_end:
        (entry_size,) = struct.unpack_from("!i", blob, off)
        if entry_size < TOC_HEAD_SIZE or off + entry_size > toc_end:
            raise SystemExit(f"bad TOC entry at {off}")
        pos, csize, usize, flag, tc = struct.unpack_from(
            "!IIIBc", blob, off + 4
        )
        name_raw = blob[off + TOC_HEAD_SIZE : off + entry_size]
        name = name_raw.decode("utf-8", "replace").rstrip("\0")
        data = blob[start + pos : start + pos + csize]
        if len(data) != csize:
            raise SystemExit(f"truncated entry {name}")
        entries.append(
            Entry(order, name, name_raw, tc, bool(flag), pos, csize, usize, data)
        )
        off += entry_size
        order += 1
    if off != toc_end:
        raise SystemExit("TOC did not end on a boundary")
    return blob, start, entries, (magic, pyver, pylib)


def pe_checksum(blob: bytes, checksum_off: int) -> int:
    total = 0
    for i in range(0, len(blob), 2):
        if i == checksum_off:
            word = 0
        elif i + 1 < len(blob):
            word = blob[i] | (blob[i + 1] << 8)
        else:
            word = blob[i]
        total += word
        total = (total & 0xFFFF) + (total >> 16)
    total = (total & 0xFFFF) + (total >> 16)
    return (total + len(blob)) & 0xFFFFFFFF


def main() -> None:
    ap = argparse.ArgumentParser()
    ap.add_argument("source", type=Path)
    ap.add_argument("output", type=Path)
    ap.add_argument(
        "--replace",
        action="append",
        default=[],
        metavar="ENTRY=LFILE",
        help=r"e.g. 'resources\base.apk=/path/to/new.apk' (backslashes as in the TOC)",
    )
    args = ap.parse_args()

    replacements: dict[str, Path] = {}
    for item in args.replace:
        name, sep, filename = item.partition("=")
        if not sep:
            raise SystemExit(f"bad --replace: {item!r}")
        replacements[name] = Path(filename)

    blob, start, entries, (magic, pyver, pylib) = parse(args.source)
    names = [e.name for e in entries]
    for name in replacements:
        if name not in names:
            raise SystemExit(f"entry not found: {name!r}")
        if names.count(name) != 1:
            raise SystemExit(f"entry name is not unique: {name!r}")

    for e in entries:
        if e.name in replacements:
            raw = replacements[e.name].read_bytes()
            e.new_data = raw
            print(
                f"replace {e.name}: {e.raw_size} -> {len(raw)} bytes "
                f"(sha256 {hashlib.sha256(raw).hexdigest()})"
            )

    # Preserve the original physical order; runtime-option entries have size 0.
    ordered = sorted(entries, key=lambda e: (e.pos, e.order))
    data_parts: list[bytes] = []
    cursor = 0
    for e in ordered:
        e.pos = cursor
        if e.name in replacements:
            e.new_data = e.new_data if e.new_data is not None else b""
            compressed = zlib.compress(e.new_data, 9)
            e.data = compressed
            e.comp_size = len(compressed)
            e.raw_size = len(e.new_data)
            e.compressed = True
        else:
            e.comp_size = len(e.data)
        data_parts.append(e.data)
        cursor += len(e.data)
        if cursor > 0xFFFFFFFF:
            raise SystemExit("archive too large for 32-bit offsets")

    data_area = b"".join(data_parts)
    toc_parts: list[bytes] = []
    for e in entries:
        entry_size = TOC_HEAD_SIZE + len(e.name_raw)
        toc_parts.append(
            struct.pack(
                "!iIIIBc",
                entry_size,
                e.pos,
                e.comp_size,
                e.raw_size,
                1 if e.compressed else 0,
                e.type_code,
            )
            + e.name_raw
        )
    toc_blob = b"".join(toc_parts)
    pkg_len = len(data_area) + len(toc_blob) + COOKIE_SIZE
    cookie = struct.pack(
        COOKIE_FMT, magic, pkg_len, len(data_area), len(toc_blob), pyver, pylib
    )
    out = bytearray(blob[:start] + data_area + toc_blob + cookie)

    # Refresh the PE checksum (optional for user-mode exes, but avoids a stale value).
    pe_off = struct.unpack_from("<I", out, 0x3C)[0]
    opt_off = pe_off + 24
    opt_magic = struct.unpack_from("<H", out, opt_off)[0]
    checksum_off = opt_off + 64
    if opt_magic in (0x10B, 0x20B):
        struct.pack_into("<I", out, checksum_off, pe_checksum(bytes(out), checksum_off))

    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_bytes(out)
    print(f"wrote {args.output} ({len(out)} bytes), entries={len(entries)}")

    # Re-open and verify every entry against what we intended to write.
    check_blob, check_start, check_entries, _ = parse(args.output)
    new_prefix = check_blob[:check_start]
    old_prefix = blob[:start]
    if (
        new_prefix[:checksum_off] != old_prefix[:checksum_off]
        or new_prefix[checksum_off + 4 :] != old_prefix[checksum_off + 4 :]
    ):
        raise SystemExit("PE prefix changed unexpectedly")
    for old, new in zip(entries, check_entries):
        if old.name != new.name or old.type_code != new.type_code:
            raise SystemExit(f"TOC mismatch: {old.name} / {new.name}")
        payload = zlib.decompress(new.data) if new.compressed else new.data
        expected = (
            old.new_data
            if old.name in replacements
            else (zlib.decompress(old.data) if old.compressed else old.data)
        )
        if payload != expected:
            raise SystemExit(f"payload mismatch: {old.name}")
    print("self-check passed")


if __name__ == "__main__":
    main()
