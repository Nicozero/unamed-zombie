#!/usr/bin/env python3
"""Validate and decode one Unity skinned-mesh pilot without emitting lossy assets.

The pilot report is an intermediate, inspectable contract for the skinned glTF
exporter. It decodes Unity's independently packed vertex streams and verifies
the renderer-specific joint order against skin records and bind poses.
"""
from __future__ import annotations

import argparse
import json
import math
import re
import struct
import sys
from pathlib import Path
from typing import Any

from unity_mesh_to_gltf import FORMAT_SIZE, FORMAT_STRUCT
from unity_skinned_mesh_inventory import _renderer_records


def _section(text: str, name: str) -> str:
    match = re.search(
        rf"(?ms)^  {re.escape(name)}:\s*(.*?)(?=^  [A-Za-z0-9_]+:|\Z)",
        text,
    )
    if not match:
        raise ValueError(f"missing Unity Mesh section {name}")
    return match.group(1)


def _parse_channels(text: str) -> list[dict[str, int]]:
    block = _section(text, "m_VertexData")
    match = re.search(r"m_Channels:\s*(.*?)(?=\n\s{4}m_DataSize:)", block, re.S)
    if not match:
        raise ValueError("missing vertex channel declarations")
    channels = [
        dict(zip(("stream", "offset", "format", "dimension"), map(int, item)))
        for item in re.findall(
            r"- stream:\s*(\d+)\s+offset:\s*(\d+)\s+"
            r"format:\s*(\d+)\s+dimension:\s*(\d+)", match.group(1)
        )
    ]
    if not channels:
        raise ValueError("no vertex channels declared")
    return channels


def _decode_streams(text: str) -> dict[str, Any]:
    block = _section(text, "m_VertexData")
    count_match = re.search(r"m_VertexCount:\s*(\d+)", block)
    size_match = re.search(r"m_DataSize:\s*(\d+)", block)
    data_match = re.search(r"_typelessdata:\s*([0-9a-fA-F]+)", block)
    if not (count_match and size_match and data_match):
        raise ValueError("incomplete vertex payload header")
    count, data_size = int(count_match.group(1)), int(size_match.group(1))
    payload = bytes.fromhex(data_match.group(1))
    if len(payload) != data_size:
        raise ValueError(f"vertex payload size {len(payload)} != declared {data_size}")
    channels = _parse_channels(text)
    strides: dict[int, int] = {}
    for c in channels:
        if c["dimension"] == 0:
            continue
        if c["format"] not in FORMAT_SIZE:
            raise ValueError(f"unsupported Unity vertex format {c['format']}")
        end = c["offset"] + c["dimension"] * FORMAT_SIZE[c["format"]]
        strides[c["stream"]] = max(strides.get(c["stream"], 0), end)
    if not strides or sorted(strides) != list(range(max(strides) + 1)):
        raise ValueError("vertex streams are sparse or absent")
    bases: dict[int, int] = {}
    cursor = 0
    for stream in sorted(strides):
        bases[stream] = cursor
        cursor += count * strides[stream]
    if cursor != len(payload):
        raise ValueError(
            f"stream layout accounts for {cursor} bytes, payload has {len(payload)}"
        )
    decoded: dict[str, Any] = {}
    for index, c in enumerate(channels):
        if c["dimension"] == 0:
            continue
        fmt = c["format"]
        code = FORMAT_STRUCT[fmt]
        width = FORMAT_SIZE[fmt]
        values = []
        for vertex in range(count):
            offset = bases[c["stream"]] + vertex * strides[c["stream"]] + c["offset"]
            values.append(list(struct.unpack_from("<" + code * c["dimension"], payload, offset)))
        decoded[str(index)] = values
    return {
        "vertex_count": count,
        "payload_bytes": data_size,
        "streams": [
            {"stream": stream, "stride": stride, "byte_length": count * stride, "base_offset": bases[stream]}
            for stream, stride in sorted(strides.items())
        ],
        "channels": channels,
        "decoded_channels": decoded,
    }


def _parse_skin(text: str, vertex_count: int, joint_count: int) -> dict[str, Any]:
    block = _section(text, "m_Skin")
    records = list(re.finditer(
        r"(?ms)^[ \\t]*- weight\\[0\\]:[ \\t]*([^\\n]+)(.*?)(?=^[ \\t]*- weight\\[0\\]:|\\Z)",
        block,
    ))
    if len(records) != vertex_count:
        raise ValueError(f"skin record count {len(records)} != vertex count {vertex_count}")
    weights_out, joints_out = [], []
    for vertex, record in enumerate(records):
        weights = [float(record.group(1))] + [
            float(x) for x in re.findall(r"weight\\[\\d\\]:\\s*([^\\s]+)", record.group(2))
        ]
        joints = [
            int(x) for x in re.findall(r"boneIndex\\[\\d\\]:\\s*(\\d+)", record.group(2))
        ]
        if len(weights) != 4 or len(joints) != 4:
            raise ValueError(f"vertex {vertex} does not have four weights and four joint indices")
        if any(not math.isfinite(w) or w < 0 for w in weights):
            raise ValueError(f"vertex {vertex} has invalid skin weights")
        if abs(sum(weights) - 1.0) > 1e-4:
            raise ValueError(f"vertex {vertex} weights sum to {sum(weights)}, not 1")
        if any(j < 0 or j >= joint_count for j, w in zip(joints, weights) if w > 0):
            raise ValueError(f"vertex {vertex} references a joint outside renderer bone order")
        weights_out.append(weights)
        joints_out.append(joints)
    return {
        "vertex_count": len(records),
        "influence_count": 4,
        "weights": weights_out,
        "joint_indices": joints_out,
        "active_joint_indices": sorted({
            joint for row, weights in zip(joints_out, weights_out)
            for joint, weight in zip(row, weights) if weight > 0
        }),
    }


def _parse_bind_poses(text: str) -> list[list[float]]:
    block = _section(text, "m_BindPose")
    matrices = re.split(r"(?m)^\s*- e00:", block)[1:]
    result = []
    for matrix_index, matrix in enumerate(matrices):
        values = [float(x) for x in re.findall(
            r"(?m)^\s+e[0-3][0-3]:\s*([^\s]+)", "  e00:" + matrix
        )]
        if len(values) != 16 or any(not math.isfinite(v) for v in values):
            raise ValueError(f"bind pose {matrix_index} does not contain 16 finite values")
        result.append(values)
    return result


def build_pilot_report(source_root: Path, mesh_relative: str, renderer_relative: str) -> dict[str, Any]:
    mesh_path = source_root / mesh_relative
    renderer_path = source_root / renderer_relative
    mesh_text = mesh_path.read_text(encoding="utf-8")
    renderers = _renderer_records(renderer_path, source_root)
    guid_match = re.search(r"(?m)^guid:\s*([0-9a-f]{32})\s*$",
                           Path(str(mesh_path) + ".meta").read_text(encoding="utf-8"))
    if not guid_match:
        raise ValueError(f"mesh GUID missing: {mesh_path}.meta")
    guid = guid_match.group(1)
    matches = [r for r in renderers if r["mesh_guid"] == guid]
    if len(matches) != 1:
        raise ValueError(f"expected one matching renderer in {renderer_relative}, found {len(matches)}")
    renderer = matches[0]
    vertex = _decode_streams(mesh_text)
    skin = _parse_skin(mesh_text, vertex["vertex_count"], renderer["bone_reference_count"])
    bind_poses = _parse_bind_poses(mesh_text)
    if len(bind_poses) != renderer["bone_reference_count"]:
        raise ValueError(
            f"bind pose count {len(bind_poses)} != renderer joint count {renderer['bone_reference_count']}"
        )
    return {
        "source_mesh": mesh_relative,
        "source_renderer": renderer_relative,
        "mesh_guid": guid,
        "renderer_component_file_id": renderer["component_file_id"],
        "renderer_root_bone": renderer["root_bone_name"],
        "joint_order": renderer["bone_names"],
        "joint_hierarchy": renderer["bone_hierarchy"],
        "vertex": {k: v for k, v in vertex.items() if k != "decoded_channels"},
        "decoded_channels": vertex["decoded_channels"],
        "skin": skin,
        "bind_pose_count": len(bind_poses),
        "bind_poses_row_major": bind_poses,
        "validation": {
            "vertex_streams_contiguous": True,
            "skin_records_match_vertices": True,
            "skin_weights_finite_nonnegative_normalized": True,
            "active_joint_indices_in_renderer_order": True,
            "bind_pose_count_matches_renderer_joints": True,
            "coordinate_conversion_applied": False,
            "gltf_exported": False,
        },
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-root", type=Path, required=True)
    parser.add_argument("--mesh", default="Assets/Mesh/Arrows.asset")
    parser.add_argument("--renderer", default="Assets/Resources/prefabs/npc/Res_Home.prefab")
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    try:
        report = build_pilot_report(args.source_root, args.mesh, args.renderer)
    except (OSError, ValueError, struct.error) as error:
        print(f"skinned mesh pilot validation failed: {error}", file=sys.stderr)
        return 1
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(
        f"Validated {report['vertex']['vertex_count']} vertices, "
        f"{len(report['joint_order'])} joints, "
        f"{report['bind_pose_count']} bind poses across "
        f"{len(report['vertex']['streams'])} vertex streams. "
        "No glTF emitted yet."
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
