#!/usr/bin/env python3
"""Convert all legacy Animation clips referenced by one Unity Animation component."""
from __future__ import annotations

import argparse
import json
import re
from pathlib import Path
from typing import Any

from unity_animation_to_gltf import convert_animation


def _slug(value: str) -> str:
    slug = re.sub(r"[^A-Za-z0-9_-]+", "_", value).strip("_")
    return slug or "unnamed"


def _manifest_path(path: Path) -> str:
    resolved = path.expanduser().resolve()
    try:
        return resolved.relative_to(Path.cwd().resolve()).as_posix()
    except ValueError:
        return resolved.as_posix()


def _output_filenames(game_object: str, clip_name: str) -> tuple[str, str]:
    game_slug = _slug(game_object)
    clip_slug = _slug(clip_name)
    return (
        f"{game_slug}_{clip_slug}.glb",
        f"{game_slug.lower()}_{clip_slug.lower()}_pilot.json",
    )


def build_clip_playback_metadata(report: dict[str, Any], component: dict[str, Any]) -> dict[str, Any]:
    """Resolve explicit Unity clip/component wrap modes without guessing Default."""
    clip_mode = report.get("clip_wrap_mode")
    component_mode = component.get("wrap_mode")
    clip_mode = int(clip_mode) if clip_mode is not None else 0
    component_mode = int(component_mode) if component_mode is not None else 0
    if clip_mode != 0:
        effective_mode = clip_mode
        resolution = "clip"
    elif component_mode != 0:
        effective_mode = component_mode
        resolution = "component"
    else:
        effective_mode = None
        resolution = "unity_default_unresolved"

    godot_modes = {1: "none", 2: "linear", 4: "pingpong", 8: "none"}
    if effective_mode is None:
        godot_mode = None
        supported = False
    elif effective_mode in godot_modes:
        godot_mode = godot_modes[effective_mode]
        supported = True
    else:
        godot_mode = None
        supported = False

    return {
        "clip_wrap_mode_unity": clip_mode,
        "component_wrap_mode_unity": component_mode,
        "effective_wrap_mode_unity": effective_mode,
        "wrap_mode_resolution": resolution,
        "godot_loop_mode": godot_mode,
        "wrap_mode_supported": supported,
        "unity_loop_time": report.get("loop_time"),
    }


def select_component_clips(
    inventory: dict[str, Any],
    source_asset: str,
    game_object: str,
) -> tuple[dict[str, Any], list[dict[str, Any]]]:
    matches = [
        component for component in inventory.get("components", [])
        if component.get("source_asset") == source_asset
        and component.get("game_object_name") == game_object
    ]
    if len(matches) != 1:
        raise ValueError(
            f"expected one Animation component for {source_asset} / {game_object}, "
            f"found {len(matches)}"
        )
    component = matches[0]
    clips = [
        clip for clip in component.get("clip_references", [])
        if clip.get("role") == "available_clip" and clip.get("source")
    ]
    unique: dict[str, dict[str, Any]] = {}
    for clip in clips:
        unique.setdefault(clip["source"], clip)
    if not unique:
        raise ValueError("selected Animation component has no available source clips")
    return component, list(unique.values())


def convert_component_animations(
    source_root: Path,
    inventory_path: Path,
    source_asset: str,
    game_object: str,
    skeleton_glb: Path,
    output_dir: Path,
    manifest_path: Path,
    allow_unbound_curves: bool = True,
) -> dict[str, Any]:
    source_root = source_root.expanduser().resolve()
    inventory_path = inventory_path.expanduser().resolve()
    skeleton_glb = skeleton_glb.expanduser().resolve()
    inventory = json.loads(inventory_path.read_text(encoding="utf-8"))
    component, clips = select_component_clips(inventory, source_asset, game_object)

    output_dir.mkdir(parents=True, exist_ok=True)
    # Remove only outputs recorded by this component's previous manifest.
    if manifest_path.exists():
        previous = json.loads(manifest_path.read_text(encoding="utf-8"))
        for entry in previous.get("exports", []):
            for key in ("output", "report"):
                recorded_path = entry.get(key)
                if not recorded_path or not str(recorded_path).strip():
                    continue
                previous_path = Path(str(recorded_path))
                if not previous_path.is_absolute():
                    previous_path = Path.cwd() / previous_path
                if previous_path.resolve().parent == output_dir.resolve():
                    previous_path.unlink(missing_ok=True)
    exports: list[dict[str, Any]] = []
    failures: list[dict[str, str]] = []
    used_names: set[str] = set()

    for clip in clips:
        name = str(clip.get("name") or Path(clip["source"]).stem)
        slug = _slug(name)
        if slug.lower() in used_names:
            slug = f"{slug}_{str(clip.get('guid', ''))[:8]}"
        used_names.add(slug.lower())
        output_filename, report_filename = _output_filenames(game_object, slug)
        output_path = output_dir / output_filename
        report_path = output_dir / report_filename
        clip_path = source_root / clip["source"]
        try:
            report = convert_animation(
                skeleton_glb,
                clip_path,
                source_root,
                output_path,
                report_path,
                allow_unbound_curves=allow_unbound_curves,
            )
            exports.append({
                "name": name,
                "guid": clip.get("guid", ""),
                "source": clip["source"],
                "output": output_path.as_posix(),
                "report": report_path.as_posix(),
                "track_count": report["track_count"],
                "animated_curve_count": report["animated_curve_count"],
                "animated_path_count": report["animated_path_count"],
                "unbound_curve_count": report["unbound_curve_count"],
                "event_count": report["event_count"],
                "duration": report["duration"],
                "playback": build_clip_playback_metadata(report, component),
            })
            print(
                f"Converted {name}: {report['track_count']} channels, "
                f"{report['animated_path_count']} animated paths, "
                f"{report['unbound_curve_count']} unbound curves, "
                f"{report['event_count']} events."
            )
        except Exception as error:
            failures.append({
                "name": name,
                "source": clip["source"],
                "error": str(error),
            })
            print(f"FAILED {name} ({clip['source']}): {error}")

    manifest = {
        "source_asset": source_asset,
        "game_object": game_object,
        "component_file_id": component.get("component_file_id", ""),
        "skeleton_glb": _manifest_path(skeleton_glb),
        "allow_unbound_curves": allow_unbound_curves,
        "clip_count": len(clips),
        "converted_count": len(exports),
        "failure_count": len(failures),
        "exports": exports,
        "failures": failures,
    }
    manifest_path.parent.mkdir(parents=True, exist_ok=True)
    manifest_path.write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    print(
        f"{game_object} animation batch: {len(exports)}/{len(clips)} converted, "
        f"{len(failures)} failed."
    )
    if not exports:
        raise RuntimeError(f"no {game_object} animations could be converted")
    return manifest


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-root", type=Path, required=True)
    parser.add_argument("--inventory", type=Path, required=True)
    parser.add_argument("--source-asset", required=True)
    parser.add_argument("--game-object", required=True)
    parser.add_argument("--skeleton-glb", type=Path, required=True)
    parser.add_argument("--output-dir", type=Path, required=True)
    parser.add_argument("--manifest", type=Path, required=True)
    parser.add_argument(
        "--strict-paths",
        action="store_true",
        help="Fail a clip instead of reporting and skipping curves absent from the prefab",
    )
    args = parser.parse_args()
    convert_component_animations(
        args.source_root,
        args.inventory,
        args.source_asset,
        args.game_object,
        args.skeleton_glb,
        args.output_dir,
        args.manifest,
        allow_unbound_curves=not args.strict_paths,
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
