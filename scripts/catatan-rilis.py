#!/usr/bin/env python3
"""Mengambil catatan rilis satu versi dari CHANGELOG.md.

Pemakaian:
    python3 scripts/catatan-rilis.py v0.1.1 > catatan.md

Mencetak isi bagian "## [0.1.1] - tanggal" (tanpa judulnya). Jika versinya
tidak ditemukan, mencetak teks pengganti supaya rilis tetap bisa dibuat.
"""
import pathlib
import re
import sys

CHANGELOG = pathlib.Path(__file__).resolve().parent.parent / "CHANGELOG.md"


def main() -> None:
    if len(sys.argv) < 2:
        print("Pemakaian: catatan-rilis.py <tag, mis. v0.1.1>", file=sys.stderr)
        sys.exit(1)
    versi = sys.argv[1].lstrip("v")
    log = CHANGELOG.read_text(encoding="utf-8")
    m = re.search(rf"^## \[{re.escape(versi)}\][^\n]*\n", log, re.M)
    if not m:
        print(f"Lihat CHANGELOG.md untuk perubahan di versi {versi}.")
        return
    sisa = log[m.end():]
    berikut = re.search(r"^## \[", sisa, re.M)
    isi = (sisa[: berikut.start()] if berikut else sisa).strip()
    print(isi if isi else f"Lihat CHANGELOG.md untuk perubahan di versi {versi}.")


if __name__ == "__main__":
    main()
