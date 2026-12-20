#!/usr/bin/env python3
"""Export a Unity prefab's complete root-bone Transform subtree as an animation-ready glTF scene."""
from __future__ import annotations

import argparse
import json
import re
import struct
from pathlib import Path
from typing import Any

from unity_skinned_mesh_export import (
    _basis_convert,
    _glb_document,
    _is_ancestor_or_self,
    _matrix_inverse,
    _matrix_multiply,
    _matrix_to_trs,
    _transform_parent_map,
)
from unity_skinned_mesh_inventory import _renderer_records
from unity_skinned_mesh_pilot import _transform_matrices


def _json_only_glb(gltf: dict[str, Any]) -> bytes:
    json_chunk = json.dumps(gltf, separators=(",", ":"), ensure_ascii=False).encode("utf-8")
    json_chunk += b" " * ((4 - len(json_chunk) % 4) % 4)
    total_length = 12 + 8 + len(json_chunk)
    return (
        struct.pack("<4sII", b"glTF", 2, total_length)
        + struct.pack("<I4s", len(json_chunk), b"JSON")
        + json_chunk
    )


def _identity() -> list[list[float]]:
    return [
        [1.0, 0.0, 0.0, 0.0],
        [0.0, 1.0, 0.0, 0.0],
        [0.0, 0.0, 1.0, 0.0],
        [0.0, 0.0, 0.0, 1.0],
    ]


def _depth_from_root(transform_id: str, root_id: str, parents: dict[str, str | None]) -> int:
    depth = 0
    current = transform_id
    visited: set[str] = set()
    while current != root_id:
        if current in visited:
            raise ValueError(f"Transform parent cycle at {current}")
        visited.add(current)
        parent = parents.get(current)
        if parent is None:
            raise ValueError(f"Transform {transform_id} is not a descendant of root {root_id}")
        current = parent
        depth += 1
    return depth


def export_skeleton(
    source_root: Path,
    renderer_relative: str,
    renderer_component_file_id: str,
    output_path: Path,
    report_path: Path,
) -> dict[str, Any]:
    source_root = source_root.expanduser().resolve()
    renderer_path = source_root / renderer_relative
    renderer_records = _renderer_records(renderer_path, source_root)
    matches = [
        record for record in renderer_records
        if record["component_file_id"] == str(renderer_component_file_id)
    ]
    if len(matches) != 1:
        raise ValueError(
            f"expected one SkinnedMeshRenderer component {renderer_component_file_id} "
            f"in {renderer_relative}, found {len(matches)}"
        )
    renderer = matches[0]
    root_id = renderer.get("root_bone_file_id")
    root_name = renderer.get("root_bone_name")
    if not root_id or not root_name:
        raise ValueError("selected SkinnedMeshRenderer has no resolvable m_RootBone")

    prefab_text = renderer_path.read_text(encoding="utf-8", errors="replace")
    globals_by_id, names_by_id, _game_object_to_transform = _transform_matrices(prefab_text)
    parents = _transform_parent_map(prefab_text)
    if root_id not in globals_by_id:
        raise ValueError(f"root-bone Transform {root_id} has no resolved global matrix")

    descendants = [
        transform_id for transform_id in parents
        if _is_ancestor_or_self(root_id, transform_id, parents)
    ]
    if root_id not in descendants:
        raise ValueError("root-bone Transform is not present in the prefab Transform map")
    descendants.sort(key=lambda item: (_depth_from_root(item, root_id, parents), item))

    root_parent_id = parents.get(root_id)
    root_parent_global = (
        globals_by_id[root_parent_id]
        if root_parent_id is not None and root_parent_id in globals_by_id
        else _identity()
    )
    root_node_by_id = {transform_id: index + 1 for index, transform_id in enumerate(descendants)}
    nodes: list[dict[str, Any]] = []

    wrapper_translation, wrapper_rotation, wrapper_scale = _matrix_to_trs(
        _basis_convert(root_parent_global)
    )
    nodes.append({
        "name": f"{root_name}_AnimationRoot",
        "translation": wrapper_translation,
        "rotation": wrapper_rotation,
        "scale": wrapper_scale,
        "children": [root_node_by_id[root_id]],
    })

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
        children = [
            child_id for child_id in descendants
            if parents.get(child_id) == transform_id
        ]
        if children:
            node["children"] = [root_node_by_id[child_id] for child_id in children]
        nodes.append(node)

    gltf = {
        "asset": {
            "version": "2.0",
            "generator": "COM Zombies Unity full Transform skeleton exporter",
            "extras": {
                "unityAnimationRootNode": root_node_by_id[root_id],
                "unityRootBoneName": root_name,
                "unitySourceRenderer": renderer_relative,
                "unityRendererComponentFileID": str(renderer_component_file_id),
            },
        },
        "scene": 0,
        "scenes": [{"nodes": [0]}],
        "nodes": nodes,
    }
    glb = _json_only_glb(gltf)
    # Re-read the JSON chunk and validate the full hierarchy before writing it.
    json_length = int.from_bytes(glb[12:16], "little")
    document = json.loads(glb[20:20 + json_length].decode("utf-8"))
    animation_root = document["asset"]["extras"]["unityAnimationRootNode"]
    if document["nodes"][animation_root]["name"] != root_name:
        raise ValueError("animation root node name does not match Unity m_RootBone")
    for index, node in enumerate(document["nodes"]):
        for child in node.get("children", []):
            if child < 0 or child >= len(document["nodes"]):
                raise ValueError(f"node {index} has out-of-range child index {child}")
        if "matrix" in node:
            raise ValueError("animation-ready Transform nodes must use TRS, not matrix")
    output_path.parent.mkdir(parents=True, exist_ok=True)
    output_path.write_bytes(glb)
    report = {
        "source_renderer": renderer_relative,
        "renderer_component_file_id": str(renderer_component_file_id),
        "root_bone_name": root_name,
        "root_bone_transform_file_id": root_id,
        "animation_root_node_index": animation_root,
        "transform_node_count": len(descendants),
        "node_count_including_wrapper": len(nodes),
        "transform_names": [names_by_id.get(item, f"Transform_{item}") for item in descendants],
        "output": output_path.as_posix(),
        "validation": {
            "all_transform_nodes_use_trs": True,
            "hierarchy_indices_valid": True,
            "animation_root_resolved": True,
        },
    }
    report_path.parent.mkdir(parents=True, exist_ok=True)
    report_path.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    return report


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-root", required=True, type=Path)
    parser.add_argument("--renderer", required=True)
    parser.add_argument("--renderer-component-id", required=True)
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--report", required=True, type=Path)
    args = parser.parse_args()
    report = export_skeleton(
        args.source_root,
        args.renderer,
        args.renderer_component_id,
        args.output,
        args.report,
    )
    print(
        f"Exported animation-ready skeleton rooted at {report['root_bone_name']}: "
        f"{report['transform_node_count']} Transform nodes."
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
