#!/usr/bin/env python3
"""Inventory serialized Unity AnimationClip curves before converting them to Godot.

This is an audit stage, not an animation exporter. It preserves source paths,
curve categories, key counts, loop settings, clip timing, events, and asset GUIDs
so a later converter can be built against measured source formats.
"""
from __future__ import annotations

import argparse
import json
import re
from collections import Counter
from pathlib import Path
from typing import Any

CURVE_FIELDS = (
    "m_RotationCurves",
    "m_CompressedRotationCurves",
    "m_EulerCurves",
    "m_PositionCurves",
    "m_ScaleCurves",
    "m_FloatCurves",
    "m_PPtrCurves",
)
GUID_RE = re.compile(r"(?m)^guid:\s*([0-9a-fA-F]{32})\s*$")


def _top_level_section(text: str, name: str) -> str:
    match = re.search(
        rf"(?ms)^  {re.escape(name)}:[ \t]*(.*?)(?=^  [A-Za-z0-9_]+:|\Z)",
        text,
    )
    return match.group(1) if match else ""


def _parse_curve_section(text: str, name: str) -> list[dict[str, Any]]:
    block = _top_level_section(text, name)
    if not block or block.strip() == "[]":
        return []
    records = re.split(r"(?m)^  - curve:\s*$", block)[1:]
    curves = []
    for index, record in enumerate(records):
        path_match = re.search(r"(?m)^    path:\s*(.*)$", record)
        attribute_match = re.search(r"(?m)^    attribute:\s*(.*)$", record)
        class_match = re.search(r"(?m)^    classID:\s*(\d+)\s*$", record)
        times = [
            float(value)
            for value in re.findall(r"(?m)^[ \t]*(?:-\s*)?time:\s*([-+0-9.eE]+)\s*$", record)
        ]
        if any(value != value or abs(value) == float("inf") for value in times):
            raise ValueError(f"{name} curve {index} contains a non-finite key time")
        curves.append({
            "path": path_match.group(1).strip() if path_match else "",
            "attribute": attribute_match.group(1).strip() if attribute_match else "",
            "class_id": int(class_match.group(1)) if class_match else None,
            "key_count": len(times),
            "first_key_time": min(times) if times else None,
            "last_key_time": max(times) if times else None,
        })
    return curves


def _parse_settings(text: str) -> dict[str, Any]:
    block = _top_level_section(text, "m_AnimationClipSettings")
    def number(field: str) -> float | None:
        match = re.search(rf"(?m)^    {field}:\s*([-+0-9.eE]+)\s*$", block)
        return float(match.group(1)) if match else None
    def flag(field: str) -> bool | None:
        value = number(field)
        return bool(value) if value is not None else None
    start = number("m_StartTime")
    stop = number("m_StopTime")
    return {
        "start_time": start,
        "stop_time": stop,
        "duration": max(0.0, stop - start) if start is not None and stop is not None else None,
        "loop_time": flag("m_LoopTime"),
        "loop_blend": flag("m_LoopBlend"),
        "cycle_offset": number("m_CycleOffset"),
        "mirror": flag("m_Mirror"),
    }


def parse_animation_clip(path: Path, source_root: Path) -> dict[str, Any]:
    text = path.read_text(encoding="utf-8", errors="replace")
    if not re.search(r"(?m)^AnimationClip:\s*$", text):
        raise ValueError(f"not a serialized Unity AnimationClip: {path}")
    name_match = re.search(r"(?m)^  m_Name:\s*(.*)$", text)
    sample_match = re.search(r"(?m)^  m_SampleRate:\s*([-+0-9.eE]+)\s*$", text)
    guid_match = GUID_RE.search(Path(str(path) + ".meta").read_text(
        encoding="utf-8", errors="ignore"
    )) if Path(str(path) + ".meta").is_file() else None

    curves_by_type = {
        field: _parse_curve_section(text, field)
        for field in CURVE_FIELDS
    }
    event_block = _top_level_section(text, "m_Events")
    event_times = [
        float(value) for value in re.findall(
            r"(?m)^[ \t]*-\s*time:\s*([-+0-9.eE]+)\s*$", event_block
        )
    ]
    event_names = re.findall(r"(?m)^\s+functionName:\s*(.*)$", event_block)
    settings = _parse_settings(text)
    all_times = [
        time
        for curves in curves_by_type.values()
        for curve in curves
        for time in (curve["first_key_time"], curve["last_key_time"])
        if time is not None
    ]
    inferred_duration = max(all_times, default=0.0)
    duration = settings["duration"]
    if duration is None:
        duration = inferred_duration

    relative = path.relative_to(source_root).as_posix()
    return {
        "source": relative,
        "guid": guid_match.group(1).lower() if guid_match else None,
        "name": name_match.group(1).strip() if name_match else path.stem,
        "serialized_version": int(re.search(r"(?m)^  serializedVersion:\s*(\d+)", text).group(1))
            if re.search(r"(?m)^  serializedVersion:\s*(\d+)", text) else None,
        "legacy": bool(re.search(r"(?m)^  m_Legacy:\s*1\s*$", text)),
        "compressed": bool(re.search(r"(?m)^  m_Compressed:\s*1\s*$", text)),
        "sample_rate": float(sample_match.group(1)) if sample_match else None,
        **settings,
        "duration": duration,
        "inferred_last_key_time": inferred_duration,
        "curve_counts": {key: len(value) for key, value in curves_by_type.items()},
        "key_counts": {key: sum(curve["key_count"] for curve in value)
                       for key, value in curves_by_type.items()},
        "curves": curves_by_type,
        "event_count": len(event_times),
        "events": [
            {"time": event_times[index] if index < len(event_times) else None,
             "function_name": event_names[index] if index < len(event_names) else ""}
            for index in range(max(len(event_times), len(event_names)))
        ],
    }


def build_inventory(source_root: Path, animation_dir: str = "Assets/AnimationClip") -> dict[str, Any]:
    source_root = source_root.expanduser().resolve()
    directory = source_root / animation_dir
    if not directory.is_dir():
        raise FileNotFoundError(f"Unity animation directory not found: {directory}")
    paths = sorted(directory.rglob("*.anim"), key=lambda item: item.as_posix().lower())
    clips = [parse_animation_clip(path, source_root) for path in paths]
    curve_totals: Counter[str] = Counter()
    key_totals: Counter[str] = Counter()
    for clip in clips:
        curve_totals.update(clip["curve_counts"])
        key_totals.update(clip["key_counts"])
    names = Counter(clip["name"] for clip in clips)
    return {
        "format": 1,
        "source_animation_directory": animation_dir,
        "clip_count": len(clips),
        "clips_with_guid": sum(clip["guid"] is not None for clip in clips),
        "total_curve_count": sum(curve_totals.values()),
        "total_key_count": sum(key_totals.values()),
        "total_event_count": sum(clip["event_count"] for clip in clips),
        "curve_counts": dict(sorted(curve_totals.items())),
        "key_counts": dict(sorted(key_totals.items())),
        "duplicate_clip_names": {
            name: count for name, count in sorted(names.items()) if count > 1
        },
        "clips": clips,
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-root", required=True, type=Path,
                        help="Unity project root containing Assets/")
    parser.add_argument("--animation-dir", default="Assets/AnimationClip",
                        help="AnimationClip directory relative to source root")
    parser.add_argument("--output", required=True, type=Path,
                        help="JSON inventory output path")
    args = parser.parse_args()
    try:
        inventory = build_inventory(args.source_root, args.animation_dir)
    except (OSError, ValueError) as error:
        parser.error(str(error))
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(inventory, indent=2) + "\n", encoding="utf-8")
    print(
        f"Inventoried {inventory['clip_count']} Unity clips, "
        f"{inventory['total_curve_count']} curves, "
        f"{inventory['total_key_count']} keys, "
        f"{inventory['total_event_count']} events."
    )
    print(f"Wrote {args.output}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
