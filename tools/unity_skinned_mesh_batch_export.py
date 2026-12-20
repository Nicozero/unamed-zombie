#!/usr/bin/env python3
"""Export every unique skinned mesh/rig variant that passed the bind-pose batch audit."""
from __future__ import annotations

import argparse
import json
import re
from pathlib import Path
from typing import Any

from unity_skinned_mesh_export import export_mesh

PILOT_MESHES = {
    "Assets/Mesh/Arrows.asset",
    "Assets/Mesh/Avatar_Cowboy_H_01.asset",
    *(f"Assets/Mesh/Skill_Cowboy_01_Broken_0{index}.asset" for index in range(1, 8)),
}


def _safe_name(value: str) -> str:
    return re.sub(r"[^A-Za-z0-9_.-]+", "_", value).strip("._") or "asset"


def _group_matches(results: list[dict[str, Any]]) -> list[dict[str, Any]]:
    groups: dict[tuple[str, tuple[str, ...]], list[dict[str, Any]]] = {}
    for record in results:
        if record.get("status") != "bind_pose_match":
            continue
        key = (record["source_mesh"], tuple(record.get("joint_order", [])))
        groups.setdefault(key, []).append(record)

    grouped = []
    for (source_mesh, joint_order), references in sorted(groups.items()):
        representative = min(
            references,
            key=lambda item: (
                0 if item["renderer"].lower().endswith(".prefab") else 1,
                len(item["renderer"]),
                item["renderer"].lower(),
                str(item["renderer_component_file_id"]),
            ),
        )
        grouped.append({
            "source_mesh": source_mesh,
            "joint_order": list(joint_order),
            "references": references,
            "representative": representative,
        })
    return grouped


def export_batch(
    source_root: Path,
    audit_path: Path,
    output_dir: Path,
    report_dir: Path,
    manifest_path: Path,
    skip_meshes: set[str] | None = None,
) -> dict[str, Any]:
    audit = json.loads(audit_path.read_text(encoding="utf-8"))
    skipped = skip_meshes if skip_meshes is not None else PILOT_MESHES
    groups = [
        group for group in _group_matches(audit.get("results", []))
        if group["source_mesh"] not in skipped
    ]
    output_dir.mkdir(parents=True, exist_ok=True)
    report_dir.mkdir(parents=True, exist_ok=True)

    exports: list[dict[str, Any]] = []
    failures: list[dict[str, str]] = []
    for group in groups:
        reference = group["representative"]
        mesh_name = _safe_name(Path(group["source_mesh"]).stem)
        renderer_name = _safe_name(Path(reference["renderer"]).stem)
        variant_name = f"{mesh_name}__{renderer_name}__{_safe_name(str(reference["renderer_component_file_id"]))}"
        glb_path = output_dir / f"{variant_name}.glb"
        report_path = report_dir / f"{variant_name}.json"
        try:
            validation = export_mesh(
                source_root,
                group["source_mesh"],
                reference["renderer"],
                glb_path,
                report_path,
                reference["renderer_component_file_id"],
            )
            exports.append({
                "source_mesh": group["source_mesh"],
                "renderer": reference["renderer"],
                "renderer_component_file_id": reference["renderer_component_file_id"],
                "joint_order": group["joint_order"],
                "reference_count_with_matching_bind_pose": len(group["references"]),
                "output": glb_path.as_posix(),
                "report": report_path.as_posix(),
                "validation": validation,
            })
        except (OSError, ValueError, KeyError, IndexError) as error:
            failures.append({
                "source_mesh": group["source_mesh"],
                "renderer": reference["renderer"],
                "error": str(error),
            })

    manifest = {
        "format": 1,
        "audited_renderer_reference_count": audit.get("renderer_reference_count", 0),
        "audited_unique_matching_mesh_count": len({
            item["source_mesh"] for item in audit.get("results", [])
            if item.get("status") == "bind_pose_match"
        }),
        "candidate_rig_variant_count": len(groups),
        "pilot_meshes_skipped": sorted(skipped),
        "export_count": len(exports),
        "failure_count": len(failures),
        "exports": exports,
        "failures": failures,
    }
    manifest_path.parent.mkdir(parents=True, exist_ok=True)
    manifest_path.write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    print(
        f"Exported {len(exports)} skinned mesh rig variants from {len(groups)} candidates; "
        f"{len(failures)} candidates failed exporter validation."
    )
    print(f"Wrote {manifest_path}")
    return manifest


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-root", required=True, type=Path)
    parser.add_argument("--audit", required=True, type=Path,
                        help="JSON produced by unity_skinned_mesh_batch_audit.py")
    parser.add_argument("--output-dir", required=True, type=Path)
    parser.add_argument("--report-dir", required=True, type=Path)
    parser.add_argument("--manifest", required=True, type=Path)
    args = parser.parse_args()
    export_batch(
        args.source_root,
        args.audit,
        args.output_dir,
        args.report_dir,
        args.manifest,
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
