#!/usr/bin/env python3
"""Copy Unity source assets that Godot 4 can import and build a GUID audit manifest.

Run from the Godot project root:
    python3 tools/import_unity_assets.py --source /path/to/COM-Zombies-2-Overhauled
Add --dry-run to audit the source without copying anything.
"""
from __future__ import annotations

import argparse
import json
import re
import shutil
from collections import Counter
from pathlib import Path

IMPORT_GROUPS = {
    "textures": {".png", ".jpg", ".jpeg", ".tga", ".bmp", ".gif", ".webp", ".svg", ".exr", ".hdr", ".psd"},
    "audio": {".wav", ".ogg", ".mp3", ".flac", ".aiff", ".aif"},
    "models": {".fbx", ".obj", ".dae", ".gltf", ".glb", ".blend"},
    "fonts": {".ttf", ".otf", ".woff", ".woff2"},
}
IMPORT_EXTENSIONS = set().union(*IMPORT_GROUPS.values())
REFERENCE_EXTENSIONS = {".mat", ".prefab", ".anim", ".controller", ".overridecontroller", ".asset", ".unity", ".mask"}
GUID_PATTERN = re.compile(r"\bguid:\s*([0-9a-fA-F]{32})")


def category_for(path: Path) -> str:
    suffix = path.suffix.lower()
    for category, extensions in IMPORT_GROUPS.items():
        if suffix in extensions:
            return category
    return "other"


def detect_file_format(path: Path) -> tuple[str, str]:
    """Return the actual extension and format for common mislabeled media files."""
    try:
        with path.open("rb") as handle:
            head = handle.read(16)
    except OSError:
        return path.suffix.lower(), "unknown"
    if head.startswith(b"\x89PNG\r\n\x1a\n"):
        return ".png", "png"
    if head.startswith(b"\xff\xd8\xff"):
        return ".jpg", "jpeg"
    if head.startswith((b"GIF87a", b"GIF89a")):
        return ".gif", "gif"
    if head.startswith(b"BM"):
        return ".bmp", "bmp"
    if head.startswith(b"8BPS"):
        return ".psd", "psd"
    if len(head) >= 12 and head[:4] == b"RIFF" and head[8:12] == b"WEBP":
        return ".webp", "webp"
    if head.startswith(b"\x76\x2f\x31\x01"):
        return ".exr", "exr"
    if head.startswith(b"RIFF") and head[8:12] == b"WAVE":
        return ".wav", "wav"
    if head.startswith(b"ID3") or (len(head) > 1 and head[0] == 0xFF and head[1] & 0xE0 == 0xE0):
        return ".mp3", "mp3"
    if head.startswith(b"OggS"):
        return ".ogg", "ogg"
    if head.startswith(b"fLaC"):
        return ".flac", "flac"
    if len(head) >= 12 and head[:4] == b"FORM" and head[8:12] in (b"AIFF", b"AIFC"):
        return ".aiff", "aiff"
    return path.suffix.lower(), "unknown"


def read_guid(meta_path: Path) -> str | None:
    try:
        match = GUID_PATTERN.search(meta_path.read_text(encoding="utf-8", errors="ignore"))
    except OSError:
        return None
    return match.group(1).lower() if match else None


def audit(source_assets: Path) -> tuple[list[Path], dict[str, str], Counter, set[str], Counter]:
    all_files = [p for p in source_assets.rglob("*") if p.is_file() and not p.name.endswith(".meta")]
    guid_to_source: dict[str, str] = {}
    for path in all_files:
        guid = read_guid(Path(str(path) + ".meta"))
        if guid:
            guid_to_source[guid] = path.relative_to(source_assets.parent).as_posix()

    imported = [p for p in all_files if p.suffix.lower() in IMPORT_EXTENSIONS]
    reference_counts: Counter = Counter()
    referenced_guids: set[str] = set()
    for path in all_files:
        if path.suffix.lower() not in REFERENCE_EXTENSIONS:
            continue
        reference_counts[path.suffix.lower()] += 1
        try:
            raw = path.read_text(encoding="utf-8", errors="ignore")
        except OSError:
            continue
        referenced_guids.update(m.group(1).lower() for m in GUID_PATTERN.finditer(raw))
    unresolved = {guid for guid in referenced_guids if guid not in guid_to_source}
    return all_files, guid_to_source, Counter(category_for(p) for p in imported), unresolved, reference_counts


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", required=True, type=Path, help="Unity project root containing Assets/")
    parser.add_argument("--destination", type=Path, default=Path("assets/unity_import"),
                        help="Godot project destination (default: assets/unity_import)")
    parser.add_argument("--dry-run", action="store_true", help="Only audit; do not copy files or write a manifest")
    args = parser.parse_args()

    source_root = args.source.expanduser().resolve()
    source_assets = source_root / "Assets"
    if not source_assets.is_dir():
        parser.error(f"No Assets/ directory found under {source_root}")

    all_files, guid_to_source, category_counts, unresolved, reference_counts = audit(source_assets)
    importable = sorted(
        (p for p in all_files if p.suffix.lower() in IMPORT_EXTENSIONS),
        key=lambda p: p.as_posix().lower(),
    )
    destination = args.destination.expanduser().resolve()
    copied_bytes = 0
    entries = []

    renamed_assets = []
    for source in importable:
        relative = source.relative_to(source_root)
        detected_extension, detected_format = detect_file_format(source)
        target_relative = relative.with_suffix(detected_extension) if detected_format != "unknown" else relative
        target = destination / target_relative
        original_target = destination / relative
        size = source.stat().st_size
        copied_bytes += size
        guid = read_guid(Path(str(source) + ".meta"))
        entry = {
            "source": relative.as_posix(),
            "destination": target_relative.as_posix(),
            "category": category_for(source),
            "guid": guid,
            "size_bytes": size,
            "detected_format": detected_format,
            "renamed_for_signature": target_relative != relative,
        }
        entries.append(entry)
        if target_relative != relative:
            renamed_assets.append(entry)
        if not args.dry_run:
            if target_relative != relative and original_target.exists():
                original_target.unlink()
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(source, target)

    material_sources = sorted(
        (p for p in all_files if p.suffix.lower() == ".mat"),
        key=lambda p: p.as_posix().lower(),
    )
    material_reference_files = []
    material_reference_bytes = 0
    for source in material_sources:
        relative = source.relative_to(source_root)
        target = destination / "_unity_reference" / relative
        material_reference_files.append(relative.as_posix())
        material_reference_bytes += source.stat().st_size
        if not args.dry_run:
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(source, target)

    unresolved_sorted = sorted(unresolved)
    manifest = {
        "format": 1,
        "source_root": str(source_root),
        "source_file_count": len(all_files),
        "importable_file_count": len(importable),
        "importable_counts": dict(sorted(category_counts.items())),
        "importable_bytes": copied_bytes,
        "renamed_asset_count": len(renamed_assets),
        "renamed_assets": renamed_assets,
        "material_reference_file_count": len(material_reference_files),
        "material_reference_bytes": material_reference_bytes,
        "material_reference_files": material_reference_files,
        "unity_reference_file_counts": dict(sorted(reference_counts.items())),
        "unresolved_guid_count": len(unresolved_sorted),
        "unresolved_guids": unresolved_sorted,
        "guid_to_source": dict(sorted(guid_to_source.items())),
        "assets": entries,
    }
    if not args.dry_run:
        destination.mkdir(parents=True, exist_ok=True)
        manifest_path = destination / "unity_asset_manifest.json"
        manifest_path.write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")

    print(f"Unity source files: {len(all_files)}")
    print(f"Importable assets: {len(importable)} ({', '.join(f'{k}={v}' for k, v in sorted(category_counts.items()))})")
    print(f"Importable bytes: {copied_bytes}")
    print(f"Files renamed to match detected media signatures: {len(renamed_assets)}")
    print(f"Unity material reference files copied: {len(material_reference_files)}")
    print(f"Unity reference files: {sum(reference_counts.values())}")
    print(f"Unresolved GUID references: {len(unresolved_sorted)}")
    if args.dry_run:
        print("Dry run only; no files copied.")
    else:
        print(f"Copied supported files and wrote {destination / 'unity_asset_manifest.json'}")
        print("Unity .prefab/.mat/.anim/.controller files are audited, not converted automatically.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
