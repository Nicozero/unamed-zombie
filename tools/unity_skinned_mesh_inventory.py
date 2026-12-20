#!/usr/bin/env python3
"""Inventory Unity skinned mesh payloads and their prefab/scene renderer links.

This is deliberately read-only: it does not convert or modify source assets.
It uses the Python standard library so it can run in a clean CI checkout.
"""
from __future__ import annotations

import argparse
import json
import re
from pathlib import Path
from typing import Any


def _int_field(pattern: str, text: str) -> int | None:
    match = re.search(pattern, text, re.MULTILINE)
    return int(match.group(1)) if match else None


def inspect_mesh(path: Path, source_root: Path) -> dict[str, Any]:
    text = path.read_text(encoding="utf-8")
    skin_block = re.search(
        r"m_Skin:\s*(.*?)(?=\n\s{2}m_BindPose:)", text, re.DOTALL
    )
    bind_block = re.search(
        r"m_BindPose:\s*(.*?)(?=\n\s{2}m_VertexData:)", text, re.DOTALL
    )
    skin_text = skin_block.group(1) if skin_block else ""
    bind_text = bind_block.group(1) if bind_block else ""
    skin_records = len(re.findall(r"(?m)^\s*- weight\[0\]:", skin_text))
    bind_pose_count = len(re.findall(r"(?m)^\s*- e00:", bind_text))
    bone_indices = [
        int(value)
        for value in re.findall(r"boneIndex\[\d+\]:\s*(\d+)", skin_text)
    ]
    streams = sorted({
        int(value)
        for value in re.findall(
            r"(?m)^\s*- stream:\s*(\d+)", text[text.find("m_Channels:"):]
        )
    })
    guid = None
    meta_path = Path(str(path) + ".meta")
    if meta_path.is_file():
        meta_text = meta_path.read_text(encoding="utf-8")
        guid_match = re.search(r"(?m)^guid:\s*([0-9a-f]{32})\s*$", meta_text)
        if guid_match:
            guid = guid_match.group(1)
    return {
        "source": path.relative_to(source_root).as_posix(),
        "guid": guid,
        "vertex_count": _int_field(r"m_VertexCount:\s*(\d+)", text),
        "skin_record_count": skin_records,
        "bind_pose_count": bind_pose_count,
        "max_bone_index": max(bone_indices) if bone_indices else None,
        "vertex_streams": streams,
        "skin_record_count_matches_vertices": (
            skin_records == _int_field(r"m_VertexCount:\s*(\d+)", text)
        ),
        "renderer_references": [],
    }


def _renderer_records(path: Path, source_root: Path) -> list[dict[str, Any]]:
    text = path.read_text(encoding="utf-8", errors="replace")
    records: list[dict[str, Any]] = []
    for block in re.split(r"(?=^--- !u!\d+ &)", text, flags=re.MULTILINE):
        if "SkinnedMeshRenderer:" not in block:
            continue
        component = re.search(r"^--- !u!\d+ &(\d+)", block, re.MULTILINE)
        mesh = re.search(
            r"m_Mesh:\s*\{fileID:\s*(-?\d+),\s*guid:\s*([0-9a-f]{32})",
            block,
        )
        bones_block = re.search(
            r"m_Bones:\s*\n(.*?)(?=\n\s{2}m_RootBone:)",
            block,
            re.DOTALL,
        )
        bones = (
            re.findall(r"fileID:\s*(-?\d+)", bones_block.group(1))
            if bones_block else []
        )
        root = re.search(r"m_RootBone:\s*\{fileID:\s*(-?\d+)", block)
        records.append({
            "scene_or_prefab": path.relative_to(source_root).as_posix(),
            "component_file_id": component.group(1) if component else None,
            "mesh_guid": mesh.group(2) if mesh else None,
            "mesh_file_id": mesh.group(1) if mesh else None,
            "bone_reference_count": len(bones),
            "root_bone_file_id": root.group(1) if root else None,
        })
    return records


def build_inventory(source_root: Path) -> dict[str, Any]:
    mesh_root = source_root / "Assets" / "Mesh"
    if not mesh_root.is_dir():
        raise FileNotFoundError(f"Unity mesh folder not found: {mesh_root}")
    meshes = []
    for path in sorted(mesh_root.rglob("*.asset")):
        record = inspect_mesh(path, source_root)
        if record["skin_record_count"] or record["bind_pose_count"]:
            meshes.append(record)

    guid_to_mesh = {
        item["guid"]: item for item in meshes if item["guid"] is not None
    }
    renderer_count = 0
    for folder in ("Assets",):
        root = source_root / folder
        for path in sorted(root.rglob("*")):
            if path.suffix not in (".prefab", ".unity") or not path.is_file():
                continue
            for renderer in _renderer_records(path, source_root):
                renderer_count += 1
                target = guid_to_mesh.get(renderer["mesh_guid"])
                if target is not None:
                    target["renderer_references"].append(renderer)

    return {
        "source_repository": "ShadowOsmium/COM-Zombies-2-Overhauled",
        "mesh_count_with_skin_or_bind_pose_data": len(meshes),
        "renderer_components_scanned": renderer_count,
        "meshes_with_guid": sum(item["guid"] is not None for item in meshes),
        "meshes_with_renderer_reference": sum(
            bool(item["renderer_references"]) for item in meshes
        ),
        "meshes": meshes,
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-root", type=Path, required=True)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    report = build_inventory(args.source_root)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(
        "Unity skinned mesh inventory: "
        f"{report['mesh_count_with_skin_or_bind_pose_data']} meshes; "
        f"{report['meshes_with_renderer_reference']} linked to renderers."
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
