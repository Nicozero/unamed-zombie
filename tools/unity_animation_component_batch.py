#!/usr/bin/env python3
"""Batch-convert every resolvable Unity legacy Animation component in the source inventory."""
from __future__ import annotations

import argparse
import json
import re
from pathlib import Path
from typing import Any

from unity_animation_batch_to_gltf import convert_component_animations
from unity_skeleton_to_gltf import (
    _depth_from_root,
    _identity,
    _json_only_glb,
)
from unity_skinned_mesh_export import (
    _basis_convert,
    _matrix_inverse,
    _matrix_multiply,
    _matrix_to_trs,
    _transform_parent_map,
)
from unity_skinned_mesh_pilot import _transform_matrices


def _slug(value: str) -> str:
    slug = re.sub(r"[^A-Za-z0-9_-]+", "_", value).strip("_")
    return slug or "unnamed"


def component_keys_from_manifest(manifest_path: Path) -> set[str]:
    """Select failed and partial components for a targeted retry."""
    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    return {
        f"{_slug(Path(item['source_asset']).stem)}_{_slug(item.get('game_object') or 'unnamed')}_{item.get('component_file_id') or 'unknown'}"
        for item in manifest.get("components", [])
        if item.get("status") in ("failed", "partial")
        and item.get("source_asset")
    }


def validate_batch_inputs(
    source_root: Path, inventory_path: Path,
    component_keys: set[str] | None = None,
) -> dict[str, Any]:
    """Check every selected prefab and unique clip path before an expensive batch run."""
    source_root = source_root.expanduser().resolve()
    inventory = json.loads(inventory_path.read_text(encoding="utf-8"))
    selected = []
    for component in inventory.get("components", []):
        if not any(
            item.get("role") == "available_clip" and item.get("source")
            for item in component.get("clip_references", [])
        ):
            continue
        key = (
            f"{_slug(Path(str(component['source_asset'])).stem)}_"
            f"{_slug(component.get('game_object_name') or 'unnamed')}_"
            f"{component.get('component_file_id') or 'unknown'}"
        )
        if component_keys is None or key in component_keys:
            selected.append(component)
    if component_keys is not None:
        available = {
            f"{_slug(Path(str(component['source_asset'])).stem)}_"
            f"{_slug(component.get('game_object_name') or 'unnamed')}_"
            f"{component.get('component_file_id') or 'unknown'}"
            for component in inventory.get("components", [])
            if any(
                item.get("role") == "available_clip" and item.get("source")
                for item in component.get("clip_references", [])
            )
        }
        for missing in sorted(component_keys - available):
            errors.append(f"unknown component key: {missing}")
    errors: list[str] = []
    checked_prefabs: set[str] = set()
    checked_clips: set[str] = set()

    def check_source_path(raw_path: str, kind: str) -> None:
        candidate = (source_root / raw_path).resolve()
        try:
            candidate.relative_to(source_root)
        except ValueError:
            errors.append(f"{kind} path escapes source root: {raw_path}")
            return
        if not candidate.is_file():
            errors.append(f"missing {kind}: {raw_path}")

    for component in selected:
        source_asset = str(component.get("source_asset") or "")
        if not source_asset:
            errors.append("selected component has no source_asset")
        elif source_asset not in checked_prefabs:
            checked_prefabs.add(source_asset)
            check_source_path(source_asset, "prefab/scene")

        for item in component.get("clip_references", []):
            if item.get("role") != "available_clip" or not item.get("source"):
                continue
            clip_source = str(item["source"])
            if clip_source not in checked_clips:
                checked_clips.add(clip_source)
                check_source_path(clip_source, "animation clip")

    return {
        "components_selected": len(selected),
        "source_assets_checked": len(checked_prefabs),
        "unique_clips_checked": len(checked_clips),
        "errors": errors,
        "valid": not errors and bool(selected),
    }


def _component_root_id(prefab_text: str, game_object_id: str) -> str:
    _, _, game_object_to_transform = _transform_matrices(prefab_text)
    transform_id = game_object_to_transform.get(str(game_object_id))
    if transform_id is None:
        raise ValueError(f"Animation GameObject {game_object_id} has no Transform")
    return transform_id


def build_component_skeleton(prefab_text: str, game_object_id: str) -> dict[str, Any]:
    """Build a path-rooted skeleton using the Animation component's own Transform."""
    globals_by_id, names_by_id, game_object_to_transform = _transform_matrices(prefab_text)
    root_id = game_object_to_transform.get(str(game_object_id))
    if root_id is None:
        raise ValueError(f"Animation GameObject {game_object_id} has no Transform")
    parents = _transform_parent_map(prefab_text)
    if root_id not in globals_by_id:
        raise ValueError(f"Animation root Transform {root_id} has no global matrix")

    descendants = [
        transform_id for transform_id in parents
        if transform_id == root_id or _is_descendant(transform_id, root_id, parents)
    ]
    descendants.sort(key=lambda item: (_depth_from_root(item, root_id, parents), item))
    root_parent_id = parents.get(root_id)
    root_parent_global = (
        globals_by_id[root_parent_id]
        if root_parent_id is not None and root_parent_id in globals_by_id
        else _identity()
    )
    node_by_id = {transform_id: index + 1 for index, transform_id in enumerate(descendants)}
    wrapper_t, wrapper_r, wrapper_s = _matrix_to_trs(_basis_convert(root_parent_global))
    nodes: list[dict[str, Any]] = [{
        "name": f"{names_by_id.get(root_id, 'AnimationRoot')}_Parent",
        "translation": wrapper_t,
        "rotation": wrapper_r,
        "scale": wrapper_s,
        "children": [node_by_id[root_id]],
    }]
    for transform_id in descendants:
        parent_id = parents.get(transform_id)
        parent_global = (
            globals_by_id[parent_id]
            if parent_id is not None and parent_id in globals_by_id
            else root_parent_global
        )
        local = _matrix_multiply(_matrix_inverse(parent_global), globals_by_id[transform_id])
        translation, rotation, scale = _matrix_to_trs(_basis_convert(local))
        node: dict[str, Any] = {
            "name": names_by_id.get(transform_id, f"Transform_{transform_id}"),
            "translation": translation,
            "rotation": rotation,
            "scale": scale,
        }
        children = [child for child in descendants if parents.get(child) == transform_id]
        if children:
            node["children"] = [node_by_id[child] for child in children]
        nodes.append(node)

    return {
        "asset": {
            "version": "2.0",
            "generator": "COM Zombies Unity legacy Animation component batch exporter",
            "extras": {
                "unityAnimationRootNode": node_by_id[root_id],
                "unityAnimationRootTransformFileID": root_id,
                "unityAnimationGameObjectFileID": str(game_object_id),
                "unityTransformNodeCount": len(descendants),
            },
        },
        "scene": 0,
        "scenes": [{"nodes": [0]}],
        "nodes": nodes,
    }


def _is_descendant(transform_id: str, root_id: str, parents: dict[str, str | None]) -> bool:
    current = transform_id
    visited: set[str] = set()
    while current in parents and current not in visited:
        visited.add(current)
        parent = parents[current]
        if parent is None:
            return False
        if parent == root_id:
            return True
        current = parent
    if current in visited:
        raise ValueError(f"Transform parent cycle at {current}")
    return False


def convert_all_components(
    source_root: Path,
    inventory_path: Path,
    output_dir: Path,
    manifest_path: Path,
    component_keys: set[str] | None = None,
) -> dict[str, Any]:
    source_root = source_root.expanduser().resolve()
    inventory = json.loads(inventory_path.read_text(encoding="utf-8"))
    output_dir.mkdir(parents=True, exist_ok=True)
    skeleton_dir = output_dir / "_skeletons"
    skeleton_dir.mkdir(parents=True, exist_ok=True)
    component_results: list[dict[str, Any]] = []
    totals = {"components_attempted": 0, "components_converted": 0,
              "components_partial": 0, "components_failed": 0,
              "clips_attempted": 0, "clips_converted": 0, "clips_failed": 0}
    eligible = []
    for component in inventory.get("components", []):
        clips = {
            item["source"]: item for item in component.get("clip_references", [])
            if item.get("role") == "available_clip" and item.get("source")
        }
        if not clips:
            continue
        source_asset = str(component["source_asset"])
        game_object = str(component.get("game_object_name") or "unnamed")
        component_id = str(component.get("component_file_id") or "unknown")
        component_key = f"{_slug(Path(source_asset).stem)}_{_slug(game_object)}_{component_id}"
        eligible.append((component_key, component))
    available_keys = {key for key, _ in eligible}
    requested_keys = component_keys if component_keys is not None else available_keys
    unknown_keys = requested_keys - available_keys
    if unknown_keys:
        raise ValueError("Unknown component keys: " + ", ".join(sorted(unknown_keys)))
    selected = [(key, component) for key, component in eligible if key in requested_keys]
    for component_key, component in selected:
        clips = {
            item["source"]: item for item in component.get("clip_references", [])
            if item.get("role") == "available_clip" and item.get("source")
        }
        totals["components_attempted"] += 1
        source_asset = str(component["source_asset"])
        game_object = str(component.get("game_object_name") or "unnamed")
        component_id = str(component.get("component_file_id") or "unknown")
        component_dir = output_dir / component_key
        skeleton_path = skeleton_dir / f"{component_key}.glb"
        component_manifest = component_dir / "manifest.json"
        try:
            prefab_text = (source_root / source_asset).read_text(encoding="utf-8", errors="replace")
            skeleton = build_component_skeleton(prefab_text, str(component.get("game_object_file_id") or ""))
            skeleton_path.write_bytes(_json_only_glb(skeleton))
            # The legacy helper selects by prefab + GameObject name. Scope its
            # input to this exact component so duplicate names/components stay distinct.
            scoped_inventory = skeleton_dir / f"{component_key}_inventory.json"
            scoped_inventory.write_text(json.dumps({
                "components": [component],
            }, indent=2) + "\n", encoding="utf-8")
            result = convert_component_animations(
                source_root, scoped_inventory, source_asset, game_object,
                skeleton_path, component_dir, component_manifest,
                allow_unbound_curves=True,
            )
            converted_count = int(result["converted_count"])
            failure_count = int(result["failure_count"])
            totals["clips_attempted"] += int(result["clip_count"])
            totals["clips_converted"] += converted_count
            totals["clips_failed"] += failure_count
            status = (
                "converted" if failure_count == 0
                else "partial" if converted_count > 0
                else "failed"
            )
            totals[f"components_{status}"] += 1
            component_results.append({
                "source_asset": source_asset, "game_object": game_object,
                "component_file_id": component_id, "status": status,
                "component_settings": {
                    "enabled": component.get("enabled"),
                    "play_automatically": component.get("play_automatically"),
                    "wrap_mode_unity": component.get("wrap_mode"),
                    "animate_physics": component.get("animate_physics"),
                    "culling_type_unity": component.get("culling_type"),
                    "default_clip": component.get("default_clip"),
                },
                "skeleton": skeleton_path.as_posix(), "manifest": component_manifest.as_posix(),
                "clip_count": result["clip_count"], "converted_count": result["converted_count"],
                "failure_count": failure_count,
                "failures": result.get("failures", []),
            })
        except Exception as error:
            totals["components_failed"] += 1
            totals["clips_attempted"] += len(clips)
            totals["clips_failed"] += len(clips)
            component_results.append({
                "source_asset": source_asset, "game_object": game_object,
                "component_file_id": component_id, "status": "failed",
                "component_settings": {
                    "enabled": component.get("enabled"),
                    "play_automatically": component.get("play_automatically"),
                    "wrap_mode_unity": component.get("wrap_mode"),
                    "animate_physics": component.get("animate_physics"),
                    "culling_type_unity": component.get("culling_type"),
                    "default_clip": component.get("default_clip"),
                },
                "clip_count": len(clips), "error": str(error),
            })
            print(f"FAILED COMPONENT {source_asset} / {game_object} ({component_id}): {error}")

    manifest = {
        "format": 1,
        "source": "Unity legacy Animation component inventory",
        "selection": "all components with at least one resolvable available clip" if component_keys is None else sorted(requested_keys),
        **totals,
        "components": component_results,
    }
    manifest_path.parent.mkdir(parents=True, exist_ok=True)
    manifest_path.write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    print(
        f"Bulk animation conversion: {totals['components_converted']}/"
        f"{totals['components_attempted']} components; {totals['clips_converted']}/"
        f"{totals['clips_attempted']} clips converted."
    )
    return manifest


def _batch_exit_code(result: dict[str, Any]) -> int:
    """Return nonzero when the batch is empty, partial, or failed."""
    if not result["clips_converted"]:
        return 1
    if result["clips_failed"] or result["components_failed"] or result["components_partial"]:
        return 2
    return 0

def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-root", type=Path, required=True)
    parser.add_argument("--inventory", type=Path, required=True)
    parser.add_argument("--output-dir", type=Path, required=True)
    parser.add_argument("--manifest", type=Path, required=True)
    parser.add_argument(
        "--preflight-only", action="store_true",
        help="Validate all selected source prefabs and unique clip files without exporting",
    )
    parser.add_argument(
        "--component-key", action="append", dest="component_keys",
        help="Convert only this exact inventory component key (repeatable; key format: sourceStem_gameObject_componentFileID)",
    )
    parser.add_argument(
        "--retry-failed-from", type=Path,
        help="Select only failed/partial components from a previous batch manifest",
    )
    args = parser.parse_args()
    if args.component_keys and args.retry_failed_from:
        parser.error("--component-key and --retry-failed-from cannot be combined")
    component_keys = set(args.component_keys) if args.component_keys else None
    if args.retry_failed_from:
        component_keys = component_keys_from_manifest(args.retry_failed_from)
    if args.preflight_only:
        report = validate_batch_inputs(args.source_root, args.inventory, component_keys)
        print(
            f"Preflight: {report['components_selected']} components, "
            f"{report['source_assets_checked']} source assets, "
            f"{report['unique_clips_checked']} unique clips."
        )
        for error in report["errors"]:
            print(f"PRECHECK FAILED: {error}")
        return 0 if report["valid"] else 1
    result = convert_all_components(
        args.source_root, args.inventory, args.output_dir, args.manifest,
        component_keys,
    )
    return _batch_exit_code(result)


if __name__ == "__main__":
    raise SystemExit(main())
