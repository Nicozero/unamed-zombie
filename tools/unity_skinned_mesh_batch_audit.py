#!/usr/bin/env python3
"""Audit bind-pose and vertex-stream compatibility for all inventoried Unity skinned meshes."""
from __future__ import annotations

import argparse
import json
import struct
from pathlib import Path
from typing import Any

from unity_skinned_mesh_pilot import build_pilot_report


def audit_inventory(source_root: Path, inventory_path: Path) -> dict[str, Any]:
    inventory = json.loads(inventory_path.read_text(encoding="utf-8"))
    meshes = inventory.get("meshes", [])
    results: list[dict[str, Any]] = []
    unreferenced: list[str] = []

    for mesh in meshes:
        source_mesh = mesh["source"]
        references = mesh.get("renderer_references", [])
        if not references:
            unreferenced.append(source_mesh)
            continue

        for reference in references:
            renderer_path = reference["scene_or_prefab"]
            component_id = str(reference["component_file_id"])
            record: dict[str, Any] = {
                "source_mesh": source_mesh,
                "renderer": renderer_path,
                "renderer_component_file_id": component_id,
                "vertex_count": mesh.get("vertex_count"),
                "joint_count": reference.get("bone_reference_count"),
            }
            try:
                report = build_pilot_report(
                    source_root,
                    source_mesh,
                    renderer_path,
                    renderer_component_file_id=component_id,
                )
                audit = report["bind_pose_matrix_audit"]
                color = report["vertex"]["channels"][2]
                record.update({
                    "status": "bind_pose_match" if audit["matches_inverse_joint_global_times_mesh_global"] else "bind_pose_mismatch",
                    "bind_pose_max_abs_error": audit["max_abs_error"],
                    "bind_pose_matches_hierarchy": audit["matches_inverse_joint_global_times_mesh_global"],
                    "stream_layout": report["vertex"]["streams"],
                    "color_channel": {
                        "stream": color["stream"],
                        "offset": color["offset"],
                        "format": color["format"],
                        "dimension": color["dimension"],
                    },
                    "active_joint_indices": report["skin"]["active_joint_indices"],
                    "joint_order": report["joint_order"],
                })
            except (OSError, UnicodeDecodeError, ValueError, struct.error, IndexError, KeyError) as error:
                record.update({"status": "audit_error", "error": str(error)})
            results.append(record)

    matches = [item for item in results if item["status"] == "bind_pose_match"]
    mismatches = [item for item in results if item["status"] == "bind_pose_mismatch"]
    errors = [item for item in results if item["status"] == "audit_error"]
    return {
        "format": 1,
        "source_mesh_count": len(meshes),
        "renderer_reference_count": len(results),
        "unreferenced_mesh_count": len(unreferenced),
        "bind_pose_match_count": len(matches),
        "bind_pose_mismatch_count": len(mismatches),
        "audit_error_count": len(errors),
        "unreferenced_meshes": unreferenced,
        "results": results,
        "best_conversion_candidates": sorted(
            matches,
            key=lambda item: (
                item.get("joint_count", 9999),
                item.get("bind_pose_max_abs_error", float("inf")),
                item["source_mesh"],
            ),
        )[:50],
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-root", required=True, type=Path)
    parser.add_argument("--inventory", required=True, type=Path,
                        help="JSON produced by unity_skinned_mesh_inventory.py")
    parser.add_argument("--output", required=True, type=Path)
    args = parser.parse_args()
    result = audit_inventory(args.source_root, args.inventory)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, indent=2) + "\n", encoding="utf-8")
    print(
        f"Audited {result['renderer_reference_count']} skinned renderer references: "
        f"{result['bind_pose_match_count']} bind-pose matches, "
        f"{result['bind_pose_mismatch_count']} mismatches, "
        f"{result['audit_error_count']} errors, "
        f"{result['unreferenced_mesh_count']} meshes without discovered renderers."
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
