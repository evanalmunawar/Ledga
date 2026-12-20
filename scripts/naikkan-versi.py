#!/usr/bin/env python3
"""Menaikkan versi Ledga.

Pemakaian:
    python3 scripts/naikkan-versi.py [kecil|menengah|besar]

  kecil     0.1.0 -> 0.1.1   (perbaikan kecil, default)
  menengah  0.1.0 -> 0.2.0   (fitur baru)
  besar     0.1.0 -> 1.0.0   (perubahan besar)

Yang diubah:
  - pubspec.yaml: version X.Y.Z+N (angka build N selalu naik 1; dipakai sebagai
    versionCode di Android)
  - CHANGELOG.md: isi "[Belum dirilis]" dipindah ke bagian versi baru bertanggal
  - lib/core/constants/app_version.dart: versi yang tampil di layar Pengaturan

Hanya versi baru (mis. 0.1.1) yang dicetak ke stdout; pesan lain ke stderr,
supaya aman dipakai di workflow: baru=$(python3 scripts/naikkan-versi.py kecil)
"""
import datetime
import pathlib
import re
import sys

ROOT = pathlib.Path(__file__).resolve().parent.parent
PUBSPEC = ROOT / "pubspec.yaml"
CHANGELOG = ROOT / "CHANGELOG.md"
VERSION_DART = ROOT / "lib" / "core" / "constants" / "app_version.dart"


def gagal(pesan: str) -> None:
    print(f"Gagal: {pesan}", file=sys.stderr)
    sys.exit(1)


def main() -> None:
    tingkat = sys.argv[1] if len(sys.argv) > 1 else "kecil"
    if tingkat not in ("kecil", "menengah", "besar"):
        gagal(f'tingkat "{tingkat}" tidak dikenal (pilih: kecil, menengah, besar)')

    # ---- pubspec.yaml ----
    pubspec = PUBSPEC.read_text(encoding="utf-8")
    m = re.search(r"^version:\s*(\d+)\.(\d+)\.(\d+)\+(\d+)\s*$", pubspec, re.M)
    if not m:
        gagal("baris `version:` di pubspec.yaml harus berformat X.Y.Z+N")
    major, minor, patch, build = (int(x) for x in m.groups())
    if tingkat == "besar":
        major, minor, patch = major + 1, 0, 0
    elif tingkat == "menengah":
        minor, patch = minor + 1, 0
    else:
        patch += 1
    build += 1
    baru = f"{major}.{minor}.{patch}"

    # ---- CHANGELOG.md ----
    log = CHANGELOG.read_text(encoding="utf-8")
    header = re.search(r"^## \[Belum dirilis\][ \t]*$", log, re.M)
    if not header:
        gagal('bagian "## [Belum dirilis]" tidak ditemukan di CHANGELOG.md')
    sisa = log[header.end():]
    berikut = re.search(r"^## \[", sisa, re.M)
    isi = sisa[: berikut.start()] if berikut else sisa
    if not re.search(r"^\s*[-*]\s+\S", isi, re.M):
        gagal(
            'bagian "[Belum dirilis]" di CHANGELOG.md masih kosong. '
            "Tulis dulu apa yang berubah, lalu jalankan lagi."
        )
    tanggal = datetime.date.today().isoformat()
    log_baru = (
        log[: header.start()]
        + "## [Belum dirilis]\n\n"
        + f"## [{baru}] - {tanggal}"
        + log[header.end():]
    )

    # ---- tulis semuanya (setelah semua pemeriksaan lolos) ----
    PUBSPEC.write_text(
        pubspec[: m.start()] + f"version: {baru}+{build}" + pubspec[m.end():],
        encoding="utf-8",
    )
    CHANGELOG.write_text(log_baru, encoding="utf-8")
    VERSION_DART.write_text(
        "// Dibuat otomatis oleh scripts/naikkan-versi.py. Jangan diubah manual.\n"
        f"const String appVersion = '{baru}';\n"
        f"const String appBuildNumber = '{build}';\n",
        encoding="utf-8",
    )
    print(f"Versi naik ke {baru}+{build}", file=sys.stderr)
    print(baru)


if __name__ == "__main__":
    main()
