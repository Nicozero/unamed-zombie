#!/usr/bin/env python3
"""Map Unity legacy Animation components to serialized AnimationClip assets."""
from __future__ import annotations

import argparse
import json
import re
from collections import Counter
from pathlib import Path
from typing import Any

GUID_RE = re.compile(r"guid:\s*([0-9a-fA-F]{32})")


def _documents(text: str) -> list[str]:
    return re.split(r"(?=^--- !u!\d+ &)", text, flags=re.MULTILINE)


def _integer(block: str, field: str) -> int | None:
    match = re.search(rf"(?m)^  {field}:\s*(-?\d+)\s*$", block)
    return int(match.group(1)) if match else None


def _bool(block: str, field: str) -> bool | None:
    value = _integer(block, field)
    return bool(value) if value is not None else None


def _clip_reference(block: str, field: str) -> dict[str, Any] | None:
    match = re.search(
        rf"{re.escape(field)}:\s*\{{fileID:\s*(-?\d+)(?:,\s*guid:\s*([0-9a-fA-F]{{32}}))?",
        block,
    )
    if not match or int(match.group(1)) == 0:
        return None
    return {"file_id": int(match.group(1)), "guid": match.group(2).lower() if match.group(2) else None}


def _animation_list(block: str) -> list[dict[str, Any]]:
    match = re.search(
        r"(?ms)^  m_Animations:[ \t]*(.*?)(?=^  [A-Za-z0-9_]+:|\Z)",
        block,
    )
    if not match or match.group(1).strip() == "[]":
        return []
    references = []
    for line in match.group(1).splitlines():
        ref = re.search(
            r"fileID:\s*(-?\d+),\s*guid:\s*([0-9a-fA-F]{32})",
            line,
        )
        if ref and int(ref.group(1)) != 0:
            references.append({"file_id": int(ref.group(1)), "guid": ref.group(2).lower()})
    return references


def build_component_inventory(source_root: Path, clip_inventory_path: Path) -> dict[str, Any]:
    source_root = source_root.expanduser().resolve()
    assets_root = source_root / "Assets"
    clip_inventory = json.loads(clip_inventory_path.read_text(encoding="utf-8"))
    clips_by_guid = {
        clip["guid"].lower(): clip
        for clip in clip_inventory.get("clips", [])
        if clip.get("guid")
    }

    components: list[dict[str, Any]] = []
    referenced_guids: set[str] = set()
    unknown_guids: set[str] = set()
    for asset_path in sorted(
        (path for path in assets_root.rglob("*")
         if path.is_file() and path.suffix.lower() in {".prefab", ".unity"}),
        key=lambda path: path.as_posix().lower(),
    ):
        try:
            raw = asset_path.read_text(encoding="utf-8", errors="replace")
        except OSError:
            continue
        documents = _documents(raw)
        object_names: dict[str, str] = {}
        for document in documents:
            header = re.search(r"^--- !u!(\d+) &(\d+)", document, re.MULTILINE)
            if not header or int(header.group(1)) != 1:
                continue
            name = re.search(r"(?m)^  m_Name:\s*(.*)$", document)
            if name:
                object_names[header.group(2)] = name.group(1).strip()

        for document in documents:
            header = re.search(r"^--- !u!(\d+) &(\d+)", document, re.MULTILINE)
            if not header or int(header.group(1)) != 111:
                continue
            if not re.search(r"(?m)^Animation:\s*$", document):
                continue
            game_object = re.search(r"m_GameObject:\s*\{fileID:\s*(-?\d+)\}", document)
            game_object_id = game_object.group(1) if game_object else None
            default_clip = _clip_reference(document, "m_Animation")
            animation_clips = _animation_list(document)
            references = []
            if default_clip:
                references.append({"role": "default_clip", **default_clip})
            references.extend({"role": "available_clip", **ref} for ref in animation_clips)

            for reference in references:
                guid = reference.get("guid")
                clip = clips_by_guid.get(guid) if guid else None
                if guid:
                    referenced_guids.add(guid)
                    if clip is None:
                        unknown_guids.add(guid)
                reference["source"] = clip.get("source") if clip else None
                reference["name"] = clip.get("name") if clip else None

            components.append({
                "source_asset": asset_path.relative_to(source_root).as_posix(),
                "component_file_id": header.group(2),
                "game_object_file_id": game_object_id,
                "game_object_name": object_names.get(game_object_id, "") if game_object_id else "",
                "enabled": _bool(document, "m_Enabled"),
                "play_automatically": _bool(document, "m_PlayAutomatically"),
                "wrap_mode": _integer(document, "m_WrapMode"),
                "animate_physics": _bool(document, "m_AnimatePhysics"),
                "culling_type": _integer(document, "m_CullingType"),
                "default_clip": default_clip,
                "available_clip_count": len(animation_clips),
                "clip_references": references,
            })

    clip_counts: Counter[str] = Counter()
    for component in components:
        for reference in component["clip_references"]:
            if reference.get("guid"):
                clip_counts[reference["guid"]] += 1

    unreferenced = [
        {"guid": clip["guid"], "source": clip["source"], "name": clip["name"]}
        for clip in clip_inventory.get("clips", [])
        if clip.get("guid") and clip["guid"].lower() not in referenced_guids
    ]
    return {
        "format": 1,
        "component_type": "Unity legacy Animation (class ID 111)",
        "source_asset_count": len({
            component["source_asset"] for component in components
        }),
        "component_count": len(components),
        "components_with_clips": sum(bool(c["clip_references"]) for c in components),
        "total_clip_reference_count": sum(clip_counts.values()),
        "unique_referenced_clip_count": len(referenced_guids - unknown_guids),
        "unknown_clip_guid_count": len(unknown_guids),
        "unknown_clip_guids": sorted(unknown_guids),
        "clips_not_referenced_by_legacy_animation_components": unreferenced,
        "components": components,
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-root", required=True, type=Path)
    parser.add_argument("--clip-inventory", required=True, type=Path)
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args()
    result = build_component_inventory(args.source_root, args.clip_inventory)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
    print(
        f"Mapped {result['component_count']} legacy Animation components across "
        f"{result['source_asset_count']} prefabs/scenes to "
        f"{result['unique_referenced_clip_count']} unique clips "
        f"({result['unknown_clip_guid_count']} unresolved GUIDs)."
    )
    print(f"Wrote {args.output}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
