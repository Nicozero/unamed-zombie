#!/usr/bin/env python3
"""Export the validated Arrows Unity skinned mesh pilot as a skinned glTF 2.0 GLB."""
from __future__ import annotations

import argparse
import json
import re
import struct
from pathlib import Path
from typing import Any

from unity_mesh_to_gltf import (
    FORMAT_SIZE, _accessor, _append_binary, _parse_submeshes,
)
from unity_skinned_mesh_pilot import (
    _matrix_inverse, _matrix_multiply, _transform_matrices, build_pilot_report,
)


def _basis_convert(matrix: list[list[float]]) -> list[list[float]]:
    """Convert a Unity column-vector transform to glTF coordinates (reflect Z)."""
    signs = (1.0, 1.0, -1.0, 1.0)
    return [
        [matrix[row][column] * signs[row] * signs[column] for column in range(4)]
        for row in range(4)
    ]


def _transform_parent_map(prefab_text: str) -> dict[str, str | None]:
    parents: dict[str, str | None] = {}
    documents = re.split(r"(?=^--- !u!\d+ &)", prefab_text, flags=re.MULTILINE)
    for document in documents:
        header = re.search(r"^--- !u!(\d+) &(\d+)", document, re.MULTILINE)
        if not header or int(header.group(1)) != 4:
            continue
        father = re.search(r"m_Father:\s*\{fileID:\s*(-?\d+)", document)
        parent_id = father.group(1) if father and father.group(1) != "0" else None
        parents[header.group(2)] = parent_id
    return parents


def _is_ancestor_or_self(candidate: str, transform_id: str, parents: dict[str, str | None]) -> bool:
    visited: set[str] = set()
    current: str | None = transform_id
    while current is not None:
        if current == candidate:
            return True
        if current in visited:
            raise ValueError(f"Transform parent cycle at {current}")
        visited.add(current)
        current = parents.get(current)
    return False


def _normalize_color_channel(values: list[list[float]], format_code: int) -> list[tuple[float, ...]]:
    """Convert Unity vertex color data to glTF floating-point COLOR_0 values."""
    if format_code not in (0, 1, 2, 3, 4, 5):
        raise ValueError(f"unsupported Unity vertex color format {format_code}")
    normalized = []
    for row in values:
        converted = []
        for value in row:
            number = float(value)
            if format_code == 2:
                number /= 255.0
            elif format_code == 3:
                number = max(-1.0, number / 127.0)
            elif format_code == 4:
                number /= 65535.0
            elif format_code == 5:
                number = max(-1.0, number / 32767.0)
            converted.append(number)
        normalized.append(tuple(converted))
    return normalized


def _column_major(matrix: list[list[float]]) -> list[float]:
    return [matrix[row][column] for column in range(4) for row in range(4)]


def _glb_document(gltf: dict[str, Any], binary: bytes) -> bytes:
    while len(binary) % 4:
        binary += b"\x00"
    gltf["buffers"] = [{"byteLength": len(binary)}]
    json_chunk = json.dumps(gltf, separators=(",", ":"), ensure_ascii=False).encode("utf-8")
    json_chunk += b" " * ((4 - len(json_chunk) % 4) % 4)
    total = 12 + 8 + len(json_chunk) + 8 + len(binary)
    return (
        struct.pack("<4sII", b"glTF", 2, total)
        + struct.pack("<I4s", len(json_chunk), b"JSON")
        + json_chunk
        + struct.pack("<I4s", len(binary), b"BIN\x00")
        + binary
    )


def _validate_glb(data: bytes, expected_vertices: int, expected_joints: int) -> dict[str, Any]:
    if len(data) < 28:
        raise ValueError("GLB is shorter than its required header and chunks")
    magic, version, declared_length = struct.unpack_from("<4sII", data, 0)
    if magic != b"glTF" or version != 2 or declared_length != len(data):
        raise ValueError("invalid GLB header")
    json_length, json_type = struct.unpack_from("<I4s", data, 12)
    if json_type != b"JSON":
        raise ValueError("first GLB chunk is not JSON")
    gltf = json.loads(data[20:20 + json_length].decode("utf-8"))
    if len(gltf.get("skins", [])) != 1:
        raise ValueError("GLB must contain exactly one skin")
    skin = gltf["skins"][0]
    if len(skin.get("joints", [])) != expected_joints:
        raise ValueError("GLB skin joint count does not match renderer bone order")
    mesh_nodes = [node for node in gltf.get("nodes", []) if "mesh" in node]
    if len(mesh_nodes) != 1 or mesh_nodes[0].get("skin") != 0:
        raise ValueError("GLB mesh node is not attached to the exported skin")
    primitives = gltf["meshes"][0]["primitives"]
    if not primitives:
        raise ValueError("GLB contains no mesh primitives")
    for primitive in primitives:
        attributes = primitive["attributes"]
        if "JOINTS_0" not in attributes or "WEIGHTS_0" not in attributes:
            raise ValueError("GLB primitive is missing skin vertex attributes")
        position = gltf["accessors"][attributes["POSITION"]]
        joints = gltf["accessors"][attributes["JOINTS_0"]]
        weights = gltf["accessors"][attributes["WEIGHTS_0"]]
        if position["count"] != expected_vertices or joints["count"] != expected_vertices or weights["count"] != expected_vertices:
            raise ValueError("GLB vertex attribute counts do not match source mesh")
        if joints["componentType"] != 5123 or joints["type"] != "VEC4":
            raise ValueError("JOINTS_0 must be unsigned-short VEC4")
        if weights["componentType"] != 5126 or weights["type"] != "VEC4":
            raise ValueError("WEIGHTS_0 must be float VEC4")
    ibm = gltf["accessors"][skin["inverseBindMatrices"]]
    if ibm["count"] != expected_joints or ibm["type"] != "MAT4":
        raise ValueError("inverse bind matrix accessor does not match joint count")
    return {
        "glb_bytes": len(data),
        "vertex_count": expected_vertices,
        "joint_count": expected_joints,
        "primitive_count": len(primitives),
        "skin_attribute_counts_valid": True,
        "inverse_bind_matrix_count_valid": True,
    }


def export_mesh(source_root: Path, mesh_relative: str, renderer_relative: str, glb_path: Path, report_path: Path, renderer_component_file_id: str | None = None) -> dict[str, Any]:
    report = build_pilot_report(source_root, mesh_relative, renderer_relative, renderer_component_file_id)
    if not report["bind_pose_matrix_audit"]["matches_inverse_joint_global_times_mesh_global"]:
        maximum_error = report["bind_pose_matrix_audit"]["max_abs_error"]
        raise ValueError(
            "source bind poses do not match resolved prefab transform hierarchy "
            f"(maximum absolute matrix error: {maximum_error:.9g}; acceptance threshold: 0.0001)"
        )

    mesh_text = (source_root / mesh_relative).read_text(encoding="utf-8")
    prefab_text = (source_root / renderer_relative).read_text(encoding="utf-8")
    channels = report["vertex"]["channels"]
    decoded = report["decoded_channels"]
    vertex_count = report["vertex"]["vertex_count"]
    joint_count = len(report["joint_order"])

    def channel_values(index: int) -> list[list[float]] | None:
        if index >= len(channels) or channels[index]["dimension"] == 0:
            return None
        return decoded[str(index)]

    positions_raw = channel_values(0)
    if positions_raw is None:
        raise ValueError("Arrows pilot has no position channel")
    positions = [(x, y, -z) for x, y, z in positions_raw]
    normals_raw = channel_values(1)
    normals = [(x, y, -z) for x, y, z in normals_raw] if normals_raw is not None else None
    uv0_raw = channel_values(3)
    uv0 = [(u, 1.0 - v) for u, v in uv0_raw] if uv0_raw is not None else None
    uv1_raw = channel_values(4)
    uv1 = [(u, 1.0 - v) for u, v in uv1_raw] if uv1_raw is not None else None
    tangent_raw = channel_values(7)
    tangents = [(x, y, -z, -w) for x, y, z, w in tangent_raw] if tangent_raw is not None else None

    index_format_match = re.search(r"m_IndexFormat:\s*(\d+)", mesh_text)
    index_format = int(index_format_match.group(1)) if index_format_match else 0
    if index_format not in (0, 1):
        raise ValueError(f"unsupported Unity index format {index_format}")
    index_size = 2 if index_format == 0 else 4
    index_match = re.search(r"m_IndexBuffer:\s*([0-9a-fA-F]+)", mesh_text)
    if not index_match:
        raise ValueError("Arrows mesh has no serialized index buffer")
    index_bytes = bytes.fromhex(index_match.group(1))
    if len(index_bytes) % index_size:
        raise ValueError("index buffer byte count is not aligned to its index format")
    indices_all = struct.unpack("<" + ("H" if index_size == 2 else "I") * (len(index_bytes) // index_size), index_bytes)
    output_index_size = 2 if vertex_count <= 65535 else 4
    output_index_type = 5123 if output_index_size == 2 else 5125

    binary = bytearray()
    views: list[dict[str, int]] = []
    accessors: list[dict[str, Any]] = []

    def add_float(values: list[tuple[float, ...]], kind: str, target: int, bounds: bool = False) -> int:
        flat = [component for row in values for component in row]
        payload = struct.pack("<" + "f" * len(flat), *flat)
        minimum = maximum = None
        if bounds:
            width = len(values[0])
            minimum = [min(row[i] for row in values) for i in range(width)]
            maximum = [max(row[i] for row in values) for i in range(width)]
        return _accessor(views, accessors, _append_binary(binary, payload, target), 5126, len(values), kind, minimum, maximum)

    attributes: dict[str, int] = {
        "POSITION": add_float(positions, "VEC3", 34962, True),
    }
    if normals is not None:
        attributes["NORMAL"] = add_float(normals, "VEC3", 34962)
    color_raw = channel_values(2)
    if color_raw is not None:
        colors = _normalize_color_channel(color_raw, channels[2]["format"])
        color_kind = "VEC4" if len(colors[0]) == 4 else "VEC3"
        attributes["COLOR_0"] = add_float(colors, color_kind, 34962)
    if uv0 is not None:
        attributes["TEXCOORD_0"] = add_float(uv0, "VEC2", 34962)
    if uv1 is not None:
        attributes["TEXCOORD_1"] = add_float(uv1, "VEC2", 34962)
    if tangents is not None:
        attributes["TANGENT"] = add_float(tangents, "VEC4", 34962)

    skin = report["skin"]
    joint_payload = struct.pack("<" + "H" * (vertex_count * 4), *[
        value for row in skin["joint_indices"] for value in row
    ])
    weight_payload = struct.pack("<" + "f" * (vertex_count * 4), *[
        value for row in skin["weights"] for value in row
    ])
    attributes["JOINTS_0"] = _accessor(
        views, accessors, _append_binary(binary, joint_payload, 34962),
        5123, vertex_count, "VEC4",
    )
    attributes["WEIGHTS_0"] = _accessor(
        views, accessors, _append_binary(binary, weight_payload, 34962),
        5126, vertex_count, "VEC4",
    )

    primitives = []
    for submesh in _parse_submeshes(mesh_text):
        if submesh["topology"] != 0:
            continue
        first = submesh["first_byte"] // index_size
        end = first + submesh["index_count"]
        if end > len(indices_all):
            raise ValueError("submesh range exceeds serialized index buffer")
        indices = [int(value) + submesh["base_vertex"] for value in indices_all[first:end]]
        if len(indices) % 3 or any(index < 0 or index >= vertex_count for index in indices):
            raise ValueError("submesh contains invalid triangle indices")
        for i in range(0, len(indices), 3):
            indices[i + 1], indices[i + 2] = indices[i + 2], indices[i + 1]
        payload = struct.pack("<" + ("H" if output_index_size == 2 else "I") * len(indices), *indices)
        index_accessor = _accessor(
            views, accessors, _append_binary(binary, payload, 34963),
            output_index_type, len(indices), "SCALAR",
            [min(indices)] if indices else [0], [max(indices)] if indices else [0],
        )
        primitives.append({"attributes": dict(attributes), "indices": index_accessor, "mode": 4})
    if not primitives:
        raise ValueError("Arrows pilot has no triangle primitives")

    renderer_id = report["renderer_component_file_id"]
    documents = re.split(r"(?=^--- !u!\d+ &)", prefab_text, flags=re.MULTILINE)
    renderer_block = next((block for block in documents if re.search(
        rf"^--- !u!\d+ &{re.escape(renderer_id)}$", block, re.MULTILINE
    )), None)
    if renderer_block is None:
        raise ValueError("renderer component block missing")
    renderer_game_object = re.search(r"m_GameObject:\s*\{fileID:\s*(-?\d+)", renderer_block)
    if not renderer_game_object:
        raise ValueError("renderer component has no GameObject")
    globals_by_id, _names_by_id, game_object_to_transform = _transform_matrices(prefab_text)
    renderer_transform_id = game_object_to_transform.get(renderer_game_object.group(1))
    if renderer_transform_id not in globals_by_id:
        raise ValueError("renderer Transform cannot be resolved")
    renderer_global = globals_by_id[renderer_transform_id]

    hierarchy = report["joint_hierarchy"]
    joint_ids = [item["transform_file_id"] for item in hierarchy]
    joint_set = set(joint_ids)
    if len(joint_set) != joint_count:
        raise ValueError("renderer joint list contains duplicate Transform IDs")
    joint_globals = {joint_id: globals_by_id[joint_id] for joint_id in joint_ids}
    root_joints = [item for item in hierarchy if item["parent_transform_file_id"] not in joint_set]
    if len(root_joints) != 1:
        raise ValueError("pilot requires exactly one root joint in the renderer bone hierarchy")
    # glTF's skin root is represented relative to the mesh renderer space.
    # The Unity skeleton root may be parented above, below, or beside the renderer;
    # its renderer-relative matrix is derived from the two resolved global transforms.

    root_node = 0
    mesh_node = 1
    joint_node_by_id = {joint_id: 2 + index for index, joint_id in enumerate(joint_ids)}
    nodes: list[dict[str, Any]] = [
        {"name": f"{Path(mesh_relative).stem}_RendererRoot", "children": [mesh_node, joint_node_by_id[root_joints[0]["transform_file_id"]]]},
        {"name": f"{Path(mesh_relative).stem}_Mesh", "mesh": 0, "skin": 0},
    ]
    for item in hierarchy:
        joint_id = item["transform_file_id"]
        parent_id = item["parent_transform_file_id"]
        parent_global = joint_globals[parent_id] if parent_id in joint_set else renderer_global
        local = _matrix_multiply(_matrix_inverse(parent_global), joint_globals[joint_id])
        converted = _basis_convert(local)
        node: dict[str, Any] = {
            "name": item["name"] or f"Joint_{joint_id}",
            "matrix": _column_major(converted),
        }
        children = [child["transform_file_id"] for child in hierarchy
                    if child["parent_transform_file_id"] == joint_id]
        if children:
            node["children"] = [joint_node_by_id[child] for child in children]
        nodes.append(node)

    bind_matrices = [
        [report["bind_poses_row_major"][index][row * 4:(row + 1) * 4] for row in range(4)]
        for index in range(joint_count)
    ]
    ibm_payload = bytearray()
    for matrix in bind_matrices:
        converted = _basis_convert(matrix)
        ibm_payload.extend(struct.pack("<16f", *_column_major(converted)))
    ibm_accessor = _accessor(
        views, accessors, _append_binary(binary, bytes(ibm_payload)),
        5126, joint_count, "MAT4",
    )

    gltf = {
        "asset": {"version": "2.0", "generator": "COM Zombies Unity skinned mesh pilot exporter"},
        "scene": 0,
        "scenes": [{"nodes": [root_node]}],
        "nodes": nodes,
        "meshes": [{"primitives": primitives}],
        "skins": [{
            "inverseBindMatrices": ibm_accessor,
            "joints": [joint_node_by_id[joint_id] for joint_id in joint_ids],
            "skeleton": joint_node_by_id[root_joints[0]["transform_file_id"]],
        }],
        "bufferViews": views,
        "accessors": accessors,
    }
    glb = _glb_document(gltf, bytes(binary))
    validation = _validate_glb(glb, vertex_count, joint_count)
    glb_path.parent.mkdir(parents=True, exist_ok=True)
    glb_path.write_bytes(glb)
    report["validation"]["coordinate_conversion_applied"] = True
    report["validation"]["gltf_exported"] = True
    report["glb_validation"] = validation
    report_path.parent.mkdir(parents=True, exist_ok=True)
    report_path.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    return validation


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-root", type=Path, required=True)
    parser.add_argument("--mesh", default="Assets/Mesh/Arrows.asset", help="Unity Mesh YAML path relative to source root")
    parser.add_argument("--renderer", default="Assets/Resources/prefabs/npc/Res_Home.prefab", help="Prefab or scene containing the matching SkinnedMeshRenderer")
    parser.add_argument("--renderer-component-id", help="Select an exact SkinnedMeshRenderer component when a prefab contains duplicate mesh references")
    parser.add_argument("--output", type=Path, required=True, help="Output GLB file")
    parser.add_argument("--report", type=Path, required=True, help="Output pilot audit JSON")
    args = parser.parse_args()
    result = export_mesh(args.source_root, args.mesh, args.renderer, args.output, args.report, args.renderer_component_id)
    print(
        f"Exported skinned GLB: {result['vertex_count']} vertices, "
        f"{result['joint_count']} joints, {result['primitive_count']} primitives."
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
