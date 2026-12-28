#!/usr/bin/env python3
"""List or extract entries from a PyInstaller one-file CArchive.

Example:
  python3 scripts/extract-carchive.py /path/to/original.exe --list --contains resources
  python3 scripts/extract-carchive.py /path/to/original.exe --outdir .private/original \
      --entry 'resources\abl_ubl.img' --entry 'resources\base.apk'
"""

from __future__ import annotations

import argparse
import hashlib
import struct
import sys
import zlib
from pathlib import Path

MAGIC = b"MEI\x0c\x0b\x0a\x0b\x0e"
COOKIE_SIZE = 88
TOC_HEAD = struct.calcsize("!iIIIBc")


def read_archive(path: Path):
    blob = path.read_bytes()
    cookie_pos = blob.rfind(MAGIC)
    if cookie_pos < 0 or len(blob) - cookie_pos != COOKIE_SIZE:
        raise SystemExit("not a one-file PyInstaller archive (missing/odd cookie)")
    magic, pkg_len, toc_off, toc_len, pyver, pylib = struct.unpack_from(
        "!8sIIII64s", blob, cookie_pos
    )
    start = cookie_pos - pkg_len + COOKIE_SIZE
    if start < 0 or toc_off + toc_len + COOKIE_SIZE != pkg_len:
        raise SystemExit("unexpected archive layout")
    entries = []
    off = start + toc_off
    end = off + toc_len
    while off < end:
        (entry_size,) = struct.unpack_from("!i", blob, off)
        if entry_size < TOC_HEAD or off + entry_size > end:
            raise SystemExit("bad TOC entry")
        pos, csize, usize, flag, tc = struct.unpack_from("!IIIBc", blob, off + 4)
        name = blob[off + TOC_HEAD : off + entry_size].decode("utf-8", "replace").rstrip("\0")
        entries.append(
            {
                "name": name,
                "pos": start + pos,
                "csize": csize,
                "usize": usize,
                "compressed": bool(flag),
                "type": tc.decode("latin1", "replace"),
            }
        )
        off += entry_size
    return blob, entries, pyver


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("exe", type=Path)
    ap.add_argument("--list", action="store_true", help="list matching entries instead of extracting")
    ap.add_argument("--contains", action="append", default=[], help="with --list: only names containing this text")
    ap.add_argument("--entry", action="append", default=[], help="exact TOC entry name to extract, repeatable")
    ap.add_argument("--outdir", type=Path, default=Path("."))
    args = ap.parse_args()

    blob, entries, pyver = read_archive(args.exe)
    if args.list:
        for e in entries:
            if args.contains and not any(s.lower() in e["name"].lower() for s in args.contains):
                continue
            print(f"{e['name']}\t{e['usize']}\t{e['type']}")
        return
    if not args.entry:
        ap.error("specify --list or one or more --entry")

    for wanted in args.entry:
        found = [e for e in entries if e["name"] == wanted]
        if not found:
            # Let a user pass forward slashes like in the extracted layout.
            alt = wanted.replace("/", "\\")
            found = [e for e in entries if e["name"] == alt]
        if not found:
            raise SystemExit(f"entry not found: {wanted!r} (use --list --contains to inspect names)")
        for e in found:
            rel = e["name"].replace("\\", "/")
            if rel.startswith("/") or ".." in Path(rel).parts:
                raise SystemExit(f"refusing unsafe entry name: {rel}")
            raw = blob[e["pos"] : e["pos"] + e["csize"]]
            data = zlib.decompress(raw) if e["compressed"] else raw
            if len(data) != e["usize"]:
                raise SystemExit(f"size mismatch for {e['name']}: {len(data)} != {e['usize']}")
            out = args.outdir / rel
            out.parent.mkdir(parents=True, exist_ok=True)
            out.write_bytes(data)
            print(f"{hashlib.sha256(data).hexdigest()}  {out}")
    print(f"archive entries={len(entries)}, Python version={pyver}")


if __name__ == "__main__":
    sys.exit(main())
