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
        # Unity aligns each vertex stream base to a 16-byte boundary.
        # Some meshes therefore contain padding between stream payloads.
        cursor = (cursor + 15) & ~15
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
        r"(?ms)^[ \t]*- weight\[0\]:[ \t]*([^\n]+)(.*?)(?=^[ \t]*- weight\[0\]:|\Z)",
        block,
    ))
    if len(records) != vertex_count:
        raise ValueError(f"skin record count {len(records)} != vertex count {vertex_count}")
    weights_out, joints_out = [], []
    for vertex, record in enumerate(records):
        weights = [float(record.group(1))] + [
            float(x) for x in re.findall(r"weight\[\d\]:\s*([^\s]+)", record.group(2))
        ]
        joints = [
            int(x) for x in re.findall(r"boneIndex\[\d\]:\s*(\d+)", record.group(2))
        ]
        if len(weights) != 4 or len(joints) != 4:
            raise ValueError(f"vertex {vertex} does not have four weights and four joint indices")
        if any(not math.isfinite(w) or w < 0 for w in weights):
            raise ValueError(f"vertex {vertex} has invalid skin weights")
        if abs(sum(weights) - 1.0) > 1e-4:
            raise ValueError(f"vertex {vertex} weights sum to {sum(weights)}, not 1")
        if any(j < 0 or j >= joint_count for j in joints):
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



def _matrix_multiply(a: list[list[float]], b: list[list[float]]) -> list[list[float]]:
    return [[sum(a[r][k] * b[k][c] for k in range(4)) for c in range(4)] for r in range(4)]


def _matrix_inverse(matrix: list[list[float]]) -> list[list[float]]:
    work = [row[:] + [1.0 if r == c else 0.0 for c in range(4)]
            for r, row in enumerate(matrix)]
    for column in range(4):
        pivot = max(range(column, 4), key=lambda row: abs(work[row][column]))
        if abs(work[pivot][column]) < 1e-12:
            raise ValueError("singular Unity transform matrix")
        work[column], work[pivot] = work[pivot], work[column]
        divisor = work[column][column]
        work[column] = [value / divisor for value in work[column]]
        for row in range(4):
            if row == column:
                continue
            factor = work[row][column]
            work[row] = [work[row][i] - factor * work[column][i] for i in range(8)]
    return [row[4:] for row in work]


def _trs_matrix(position: list[float], rotation: list[float], scale: list[float]) -> list[list[float]]:
    # Unity serializes quaternion components as decimal floats. Normalize the
    # rounded values before constructing a rotation matrix; otherwise tiny
    # quaternion length errors accumulate down a deep prefab hierarchy and
    # create false bind-pose mismatches.
    quaternion_length = math.sqrt(sum(component * component for component in rotation))
    if quaternion_length < 1e-12:
        raise ValueError("Unity Transform has a zero-length local rotation quaternion")
    x, y, z, w = (component / quaternion_length for component in rotation)
    xx, yy, zz = x*x, y*y, z*z
    xy, xz, yz = x*y, x*z, y*z
    wx, wy, wz = w*x, w*y, w*z
    return [
        [(1-2*(yy+zz))*scale[0], 2*(xy-wz)*scale[1], 2*(xz+wy)*scale[2], position[0]],
        [2*(xy+wz)*scale[0], (1-2*(xx+zz))*scale[1], 2*(yz-wx)*scale[2], position[1]],
        [2*(xz-wy)*scale[0], 2*(yz+wx)*scale[1], (1-2*(xx+yy))*scale[2], position[2]],
        [0.0, 0.0, 0.0, 1.0],
    ]


def _yaml_vector(block: str, field: str, keys: tuple[str, ...]) -> list[float]:
    match = re.search(rf"{field}:\s*\{{([^}}]+)\}}", block)
    if not match:
        raise ValueError(f"missing Transform field {field}")
    values = {key: float(value) for key, value in re.findall(
        r"([xyzw]):\s*([-+0-9.eE]+)", match.group(1)
    )}
    if any(key not in values for key in keys):
        raise ValueError(f"incomplete Transform field {field}")
    return [values[key] for key in keys]


def _transform_matrices(prefab_text: str) -> tuple[dict[str, list[list[float]]], dict[str, str], dict[str, str]]:
    documents = re.split(r"(?=^--- !u!\d+ &)", prefab_text, flags=re.MULTILINE)
    names: dict[str, str] = {}
    transforms: dict[str, dict[str, Any]] = {}
    game_object_to_transform: dict[str, str] = {}
    for document in documents:
        header = re.search(r"^--- !u!(\d+) &(\d+)", document, re.MULTILINE)
        if not header:
            continue
        class_id, file_id = int(header.group(1)), header.group(2)
        if class_id == 1:
            name = re.search(r"^\s+m_Name:\s*(.*)$", document, re.MULTILINE)
            if name:
                names[file_id] = name.group(1).strip()
        elif class_id == 4:
            game_object = re.search(r"m_GameObject:\s*\{fileID:\s*(-?\d+)", document)
            father = re.search(r"m_Father:\s*\{fileID:\s*(-?\d+)", document)
            if not game_object:
                continue
            position = _yaml_vector(document, "m_LocalPosition", ("x", "y", "z"))
            rotation = _yaml_vector(document, "m_LocalRotation", ("x", "y", "z", "w"))
            scale = _yaml_vector(document, "m_LocalScale", ("x", "y", "z"))
            parent = father.group(1) if father and father.group(1) != "0" else None
            transforms[file_id] = {
                "game_object": game_object.group(1),
                "parent": parent,
                "local": _trs_matrix(position, rotation, scale),
            }
            game_object_to_transform[game_object.group(1)] = file_id

    cache: dict[str, list[list[float]]] = {}
    visiting: set[str] = set()

    def global_matrix(transform_id: str) -> list[list[float]]:
        if transform_id in cache:
            return cache[transform_id]
        if transform_id in visiting:
            raise ValueError(f"Transform parent cycle at {transform_id}")
        record = transforms.get(transform_id)
        if record is None:
            return [[1.0 if r == c else 0.0 for c in range(4)] for r in range(4)]
        visiting.add(transform_id)
        parent = record["parent"]
        result = _matrix_multiply(global_matrix(parent), record["local"]) if parent in transforms else record["local"]
        visiting.remove(transform_id)
        cache[transform_id] = result
        return result

    for transform_id in transforms:
        global_matrix(transform_id)
    return (
        cache,
        {transform_id: names.get(record["game_object"], "")
         for transform_id, record in transforms.items()},
        game_object_to_transform,
    )


def _audit_bind_pose_matrices(
    prefab_text: str, renderer_component_file_id: str,
    joint_transform_ids: list[str], bind_poses: list[list[float]],
    tolerance: float = 1e-4,
) -> dict[str, Any]:
    if tolerance < 0:
        raise ValueError("bind-pose tolerance must be non-negative")
    documents = re.split(r"(?=^--- !u!\d+ &)", prefab_text, flags=re.MULTILINE)
    renderer_block = next((block for block in documents
                           if re.search(rf"^--- !u!\d+ &{re.escape(renderer_component_file_id)}$", block, re.MULTILINE)), None)
    if renderer_block is None:
        raise ValueError("renderer component block not found for matrix audit")
    game_object = re.search(r"m_GameObject:\s*\{fileID:\s*(-?\d+)", renderer_block)
    if not game_object:
        raise ValueError("renderer has no GameObject reference")
    globals_by_id, _names_by_id, game_object_to_transform = _transform_matrices(prefab_text)
    transform_id = game_object_to_transform.get(game_object.group(1))
    if transform_id is None:
        raise ValueError("could not resolve renderer GameObject to its Transform")
    mesh_global = globals_by_id[transform_id]
    errors = []
    for index, joint_id in enumerate(joint_transform_ids):
        if joint_id not in globals_by_id:
            raise ValueError(f"joint Transform {joint_id} missing from prefab")
        expected = _matrix_multiply(_matrix_inverse(globals_by_id[joint_id]), mesh_global)
        source = [bind_poses[index][row*4:(row+1)*4] for row in range(4)]
        errors.append(max(abs(expected[r][c] - source[r][c])
                          for r in range(4) for c in range(4)))
    maximum = max(errors, default=0.0)
    return {
        "per_joint_max_abs_error": errors,
        "max_abs_error": maximum,
        "matches_inverse_joint_global_times_mesh_global": maximum <= tolerance,
        "acceptance_tolerance": tolerance,
        "matrix_convention": "Unity row-major fields; column-vector TRS; bindPose = inverse(jointGlobal) * rendererGlobal",
    }

def _transform_point(matrix: list[list[float]], point: list[float]) -> list[float]:
    vector = [float(point[0]), float(point[1]), float(point[2]), 1.0]
    result = [
        sum(matrix[row][column] * vector[column] for column in range(4))
        for row in range(4)
    ]
    if abs(result[3]) < 1e-12:
        raise ValueError("point transformed to an invalid homogeneous coordinate")
    return [result[index] / result[3] for index in range(3)]


def _audit_rest_pose_deformation(
    positions: list[list[float]],
    skin: dict[str, Any],
    bind_poses: list[list[float]],
    joint_globals: list[list[list[float]]],
    renderer_global: list[list[float]],
) -> dict[str, Any]:
    renderer_inverse = _matrix_inverse(renderer_global)
    matrices = [
        [bind_pose[row * 4:(row + 1) * 4] for row in range(4)]
        for bind_pose in bind_poses
    ]
    displacements: list[float] = []
    weight_sums: list[float] = []
    max_displacement = 0.0
    max_vertex_index = -1

    for vertex_index, source_position in enumerate(positions):
        deformed = [0.0, 0.0, 0.0]
        weight_sum = 0.0
        for influence in range(4):
            weight = float(skin["weights"][vertex_index][influence])
            joint_index = int(skin["joint_indices"][vertex_index][influence])
            if weight <= 0.0:
                continue
            if joint_index < 0 or joint_index >= len(joint_globals):
                raise ValueError(
                    f"vertex {vertex_index} references invalid joint {joint_index}"
                )
            bind_position = _transform_point(matrices[joint_index], source_position)
            world_position = _transform_point(joint_globals[joint_index], bind_position)
            mesh_position = _transform_point(renderer_inverse, world_position)
            for axis in range(3):
                deformed[axis] += mesh_position[axis] * weight
            weight_sum += weight
        if abs(weight_sum - 1.0) > 1e-4:
            raise ValueError(
                f"vertex {vertex_index} skin weights sum to {weight_sum}, expected 1"
            )
        weight_sums.append(weight_sum)
        displacement = math.sqrt(sum(
            (deformed[axis] - float(source_position[axis])) ** 2
            for axis in range(3)
        ))
        displacements.append(displacement)
        if displacement > max_displacement:
            max_displacement = displacement
            max_vertex_index = vertex_index

    ordered = sorted(displacements)
    rms = math.sqrt(sum(value * value for value in ordered) / len(ordered)) if ordered else 0.0
    p95 = ordered[min(len(ordered) - 1, int(0.95 * len(ordered)))] if ordered else 0.0
    return {
        "vertex_count": len(positions),
        "max_displacement_units": max_displacement,
        "max_displacement_vertex": max_vertex_index,
        "p95_displacement_units": p95,
        "rms_displacement_units": rms,
        "weight_sum_min": min(weight_sums) if weight_sums else 0.0,
        "weight_sum_max": max(weight_sums) if weight_sums else 0.0,
    }


def build_pilot_report(
    source_root: Path, mesh_relative: str, renderer_relative: str,
    renderer_component_file_id: str | None = None,
    bind_pose_tolerance: float = 1e-4,
) -> dict[str, Any]:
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
    if renderer_component_file_id is not None:
        matches = [r for r in matches if r["component_file_id"] == str(renderer_component_file_id)]
    if len(matches) != 1:
        selector = f" for component {renderer_component_file_id}" if renderer_component_file_id is not None else ""
        raise ValueError(f"expected one matching renderer in {renderer_relative}{selector}, found {len(matches)}")
    renderer = matches[0]
    vertex = _decode_streams(mesh_text)
    skin = _parse_skin(mesh_text, vertex["vertex_count"], renderer["bone_reference_count"])
    bind_poses = _parse_bind_poses(mesh_text)
    if len(bind_poses) != renderer["bone_reference_count"]:
        raise ValueError(
            f"bind pose count {len(bind_poses)} != renderer joint count {renderer['bone_reference_count']}"
        )
    prefab_text = renderer_path.read_text(encoding="utf-8")
    matrix_audit = _audit_bind_pose_matrices(
        prefab_text,
        renderer["component_file_id"],
        [item["transform_file_id"] for item in renderer["bone_hierarchy"]],
        bind_poses,
        bind_pose_tolerance,
    )
    globals_by_id, _names_by_id, game_object_to_transform = _transform_matrices(prefab_text)
    renderer_documents = re.split(r"(?=^--- !u!\\d+ &)", prefab_text, flags=re.MULTILINE)
    renderer_block = next((block for block in renderer_documents if re.search(
        rf"^--- !u!\\d+ &{re.escape(renderer['component_file_id'])}$", block, re.MULTILINE
    )), None)
    if renderer_block is None:
        raise ValueError("renderer component block missing during rest-pose audit")
    renderer_game_object = re.search(r"m_GameObject:\\s*\\{fileID:\\s*(-?\\d+)", renderer_block)
    if not renderer_game_object:
        raise ValueError("renderer component has no GameObject during rest-pose audit")
    renderer_transform_id = game_object_to_transform.get(renderer_game_object.group(1))
    if renderer_transform_id not in globals_by_id:
        raise ValueError("renderer Transform missing during rest-pose audit")
    joint_globals = [
        globals_by_id[item["transform_file_id"]]
        for item in renderer["bone_hierarchy"]
    ]
    rest_pose_audit = _audit_rest_pose_deformation(
        vertex["decoded_channels"]["0"],
        skin,
        bind_poses,
        joint_globals,
        globals_by_id[renderer_transform_id],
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
        "bind_pose_matrix_audit": matrix_audit,
        "rest_pose_deformation_audit": rest_pose_audit,
        "validation": {
            "vertex_streams_contiguous": True,
            "skin_records_match_vertices": True,
            "skin_weights_finite_nonnegative_normalized": True,
            "active_joint_indices_in_renderer_order": True,
            "bind_pose_count_matches_renderer_joints": True,
            "bind_pose_matrices_match_transform_hierarchy": matrix_audit["matches_inverse_joint_global_times_mesh_global"],
            "coordinate_conversion_applied": False,
            "gltf_exported": False,
        },
    }


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-root", type=Path, required=True)
    parser.add_argument("--mesh", default="Assets/Mesh/Arrows.asset")
    parser.add_argument("--renderer", default="Assets/Resources/prefabs/npc/Res_Home.prefab")
    parser.add_argument("--renderer-component-id", help="Select an exact SkinnedMeshRenderer component when a prefab contains duplicate mesh references")
    parser.add_argument("--bind-pose-tolerance", type=float, default=1e-4,
                        help="Maximum accepted absolute bind-pose matrix error (default: 0.0001)")
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    try:
        report = build_pilot_report(
            args.source_root, args.mesh, args.renderer, args.renderer_component_id,
            args.bind_pose_tolerance,
        )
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
