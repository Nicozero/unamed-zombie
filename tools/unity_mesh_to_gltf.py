#!/usr/bin/env python3
"""Convert readable, static Unity YAML Mesh assets to binary glTF 2.0.

This intentionally skips skinned meshes and unsupported vertex stream layouts.
It uses only the Python standard library so it can run in a clean checkout.
"""
from __future__ import annotations

import argparse
import json
import re
import struct
from pathlib import Path
from typing import Any

FORMAT_SIZE = {
    0: 4, 1: 2, 2: 1, 3: 1, 4: 2, 5: 2,
    6: 1, 7: 1, 8: 2, 9: 2, 10: 4, 11: 4,
}
FORMAT_STRUCT = {
    0: "f", 1: "e", 2: "B", 3: "b", 4: "H", 5: "h",
    6: "B", 7: "b", 8: "H", 9: "h", 10: "I", 11: "i",
}


def _required_int(pattern: str, text: str, label: str) -> int:
    match = re.search(pattern, text, re.MULTILINE)
    if not match:
        raise ValueError(f"missing {label}")
    return int(match.group(1))


def _parse_channels(text: str) -> list[dict[str, int]]:
    block_match = re.search(
        r"m_Channels:\s*(.*?)(?=\n\s{4}m_DataSize:)", text, re.DOTALL
    )
    if not block_match:
        raise ValueError("missing vertex channels")
    pattern = re.compile(
        r"- stream:\s*(\d+)\s+offset:\s*(\d+)\s+"
        r"format:\s*(\d+)\s+dimension:\s*(\d+)",
        re.MULTILINE,
    )
    channels = []
    for match in pattern.finditer(block_match.group(1)):
        stream, offset, fmt, dimension = map(int, match.groups())
        channels.append(
            {"stream": stream, "offset": offset, "format": fmt, "dimension": dimension}
        )
    if not channels:
        raise ValueError("no vertex channel entries")
    return channels


def _parse_submeshes(text: str) -> list[dict[str, int]]:
    block_match = re.search(
        r"m_SubMeshes:\s*(.*?)(?=\n\s{2}m_Shapes:)", text, re.DOTALL
    )
    if not block_match:
        raise ValueError("missing submeshes")
    pattern = re.compile(
        r"- serializedVersion:\s*\d+\s+"
        r"firstByte:\s*(\d+)\s+"
        r"indexCount:\s*(\d+)\s+"
        r"topology:\s*(\d+)\s+"
        r"(?:baseVertex:\s*(-?\d+)\s+)?"
        r"firstVertex:\s*\d+\s+vertexCount:\s*\d+",
        re.MULTILINE,
    )
    result = []
    for match in pattern.finditer(block_match.group(1)):
        first_byte, count, topology = map(int, match.groups()[:3])
        base_vertex = int(match.group(4)) if match.group(4) is not None else 0
        result.append(
            {
                "first_byte": first_byte,
                "index_count": count,
                "topology": topology,
                "base_vertex": base_vertex,
            }
        )
    if not result:
        raise ValueError("no supported submesh entries")
    return result


def _read_channel(
    data: bytes,
    vertex_count: int,
    stride: int,
    channel: dict[str, int],
    expected_dimension: int,
) -> list[tuple[float, ...]] | None:
    if channel["dimension"] < expected_dimension:
        return None
    fmt = channel["format"]
    if fmt not in FORMAT_SIZE:
        return None
    component_format = FORMAT_STRUCT[fmt]
    component_size = FORMAT_SIZE[fmt]
    dimension = channel["dimension"]
    if channel["stream"] != 0:
        return None
    values: list[tuple[float, ...]] = []
    for vertex_index in range(vertex_count):
        start = vertex_index * stride + channel["offset"]
        end = start + dimension * component_size
        if end > len(data):
            raise ValueError("vertex channel reads beyond vertex data")
        unpacked = struct.unpack_from("<" + component_format * dimension, data, start)
        converted = []
        for value in unpacked[:expected_dimension]:
            if fmt == 2:
                converted.append(float(value) / 255.0)
            elif fmt == 3:
                converted.append(max(-1.0, float(value) / 127.0))
            elif fmt == 4:
                converted.append(float(value) / 65535.0)
            elif fmt == 5:
                converted.append(max(-1.0, float(value) / 32767.0))
            else:
                converted.append(float(value))
        values.append(tuple(converted))
    return values


def _append_binary(buffer: bytearray, payload: bytes, target: int | None = None) -> dict[str, int]:
    while len(buffer) % 4:
        buffer.append(0)
    offset = len(buffer)
    buffer.extend(payload)
    view = {"buffer": 0, "byteOffset": offset, "byteLength": len(payload)}
    if target is not None:
        view["target"] = target
    return view


def _accessor(
    views: list[dict[str, int]],
    accessors: list[dict[str, Any]],
    view: dict[str, int],
    component_type: int,
    count: int,
    kind: str,
    minimum: list[float] | list[int] | None = None,
    maximum: list[float] | list[int] | None = None,
) -> int:
    views.append(view)
    accessor: dict[str, Any] = {
        "bufferView": len(views) - 1,
        "componentType": component_type,
        "count": count,
        "type": kind,
    }
    if minimum is not None:
        accessor["min"] = minimum
    if maximum is not None:
        accessor["max"] = maximum
    accessors.append(accessor)
    return len(accessors) - 1


def convert_mesh_text(text: str) -> tuple[bytes | None, dict[str, Any]]:
    """Return (GLB bytes, metadata); unsupported meshes return (None, metadata)."""
    try:
        if re.search(r"m_Skin:\s*\n\s*-", text) or re.search(
            r"m_BindPose:\s*\n\s*-", text
        ):
            raise ValueError("skinned mesh requires a skeleton/skin conversion")
        vertex_count = _required_int(r"m_VertexCount:\s*(\d+)", text, "vertex count")
        # Older Unity Mesh YAML versions omit m_IndexFormat; Unity's serialized
        # default is UInt16 (0). Treat absence as that legacy default.
        index_format_match = re.search(r"m_IndexFormat:\s*(\d+)", text)
        index_format = int(index_format_match.group(1)) if index_format_match else 0
        if index_format not in (0, 1):
            raise ValueError(f"unsupported index format {index_format}")
        index_size = 2 if index_format == 0 else 4
        output_index_size = 2 if vertex_count <= 65535 else 4
        output_index_component_type = 5123 if output_index_size == 2 else 5125
        channels = _parse_channels(text)
        vertex_data_match = re.search(r"_typelessdata:\s*([0-9a-fA-F]+)", text)
        index_data_match = re.search(r"m_IndexBuffer:\s*([0-9a-fA-F]+)", text)
        if not vertex_data_match or not index_data_match:
            raise ValueError("missing serialized vertex or index bytes")
        vertex_data = bytes.fromhex(vertex_data_match.group(1))
        index_data = bytes.fromhex(index_data_match.group(1))
        if any(channel["stream"] != 0 and channel["dimension"] > 0 for channel in channels):
            raise ValueError("multiple vertex streams are not supported yet")
        if any(channel["dimension"] > 0 and channel["format"] not in FORMAT_SIZE for channel in channels):
            raise ValueError("unsupported vertex component format")
        stride = max(
            channel["offset"] + channel["dimension"] * FORMAT_SIZE.get(channel["format"], 0)
            for channel in channels
        )
        if stride <= 0 or len(vertex_data) < vertex_count * stride:
            raise ValueError("vertex buffer is shorter than its declared layout")
        position = _read_channel(vertex_data, vertex_count, stride, channels[0], 3)
        if position is None:
            raise ValueError("position channel is missing or unsupported")
        normal = _read_channel(vertex_data, vertex_count, stride, channels[1], 3) if len(channels) > 1 else None
        color = _read_channel(vertex_data, vertex_count, stride, channels[2], 4) if len(channels) > 2 else None
        uv = _read_channel(vertex_data, vertex_count, stride, channels[3], 2) if len(channels) > 3 else None
        tangent = _read_channel(vertex_data, vertex_count, stride, channels[7], 4) if len(channels) > 7 else None

        # Unity and glTF use different handedness. Reflect Z and reverse triangle winding.
        position = [(x, y, -z) for x, y, z in position]
        if normal is not None:
            normal = [(x, y, -z) for x, y, z in normal]
        if uv is not None:
            uv = [(u, 1.0 - v) for u, v in uv]
        tangent_values = None
        if tangent is not None:
            raw_tangent = _read_channel(vertex_data, vertex_count, stride, channels[7], 4)
            if raw_tangent is not None:
                tangent_values = [(x, y, -z, -w) for x, y, z, w in raw_tangent]

        submeshes = _parse_submeshes(text)
        index_count_total = len(index_data) // index_size
        all_indices = struct.unpack(
            "<" + ("H" if index_size == 2 else "I") * index_count_total,
            index_data[: index_count_total * index_size],
        )
        primitives: list[dict[str, Any]] = []
        combined_triangle_indices: list[int] = []
        triangle_count = 0
        triangle_submesh_count = 0
        binary = bytearray()
        views: list[dict[str, int]] = []
        accessors: list[dict[str, Any]] = []

        def add_float_attribute(values: list[tuple[float, ...]], kind: str, target: int, bounds: bool = False) -> int:
            flat = [component for row in values for component in row]
            payload = struct.pack("<" + "f" * len(flat), *flat)
            minimum = maximum = None
            if bounds:
                width = len(values[0])
                minimum = [min(row[i] for row in values) for i in range(width)]
                maximum = [max(row[i] for row in values) for i in range(width)]
            return _accessor(
                views, accessors, _append_binary(binary, payload, target),
                5126, len(values), kind, minimum, maximum
            )

        position_accessor = add_float_attribute(position, "VEC3", 34962, True)
        attributes = {"POSITION": position_accessor}
        if normal is not None:
            attributes["NORMAL"] = add_float_attribute(normal, "VEC3", 34962)
        if color is not None:
            attributes["COLOR_0"] = add_float_attribute(color, "VEC4", 34962)
        if uv is not None:
            attributes["TEXCOORD_0"] = add_float_attribute(uv, "VEC2", 34962)
        if tangent_values is not None:
            attributes["TANGENT"] = add_float_attribute(tangent_values, "VEC4", 34962)

        for submesh in submeshes:
            if submesh["topology"] != 0:
                continue
            first_index = submesh["first_byte"] // index_size
            end_index = first_index + submesh["index_count"]
            if end_index > len(all_indices):
                raise ValueError("submesh index range exceeds index buffer")
            indices = [
                int(value) + submesh["base_vertex"]
                for value in all_indices[first_index:end_index]
            ]
            if len(indices) % 3:
                raise ValueError("triangle submesh index count is not divisible by three")
            if any(index < 0 or index >= vertex_count for index in indices):
                raise ValueError("submesh references an invalid vertex")
            for index in range(0, len(indices), 3):
                indices[index + 1], indices[index + 2] = indices[index + 2], indices[index + 1]
            combined_triangle_indices.extend(indices)
            triangle_count += len(indices) // 3
            triangle_submesh_count += 1

        if not combined_triangle_indices:
            raise ValueError("mesh has no triangle primitives")
        # The current converter does not export Unity material assignments.
        # Keeping one primitive avoids Godot's 256-surface per-mesh limit while
        # preserving every triangle and its vertex indices.
        index_payload = struct.pack(
            "<" + ("H" if output_index_size == 2 else "I") * len(combined_triangle_indices),
            *combined_triangle_indices,
        )
        index_accessor = _accessor(
            views, accessors, _append_binary(binary, index_payload, 34963),
            output_index_component_type, len(combined_triangle_indices), "SCALAR",
            [min(combined_triangle_indices)], [max(combined_triangle_indices)],
        )
        primitives.append({"attributes": dict(attributes), "indices": index_accessor, "mode": 4})

        if not primitives:
            raise ValueError("mesh has no triangle primitives")
        while len(binary) % 4:
            binary.append(0)
        gltf = {
            "asset": {"version": "2.0", "generator": "COM Zombies Unity YAML mesh converter"},
            "scene": 0,
            "scenes": [{"nodes": [0]}],
            "nodes": [{"mesh": 0}],
            "meshes": [{"primitives": primitives}],
            "buffers": [{"byteLength": len(binary)}],
            "bufferViews": views,
            "accessors": accessors,
        }
        json_chunk = json.dumps(gltf, separators=(",", ":"), ensure_ascii=False).encode("utf-8")
        json_chunk += b" " * ((4 - len(json_chunk) % 4) % 4)
        bin_chunk = bytes(binary)
        total_length = 12 + 8 + len(json_chunk) + 8 + len(bin_chunk)
        glb = (
            struct.pack("<4sII", b"glTF", 2, total_length)
            + struct.pack("<I4s", len(json_chunk), b"JSON")
            + json_chunk
            + struct.pack("<I4s", len(bin_chunk), b"BIN\x00")
            + bin_chunk
        )
        return glb, {
            "vertices": vertex_count,
            "triangles": triangle_count,
            "primitives": len(primitives),
            "source_submeshes": len(submeshes),
            "triangle_submeshes": triangle_submesh_count,
            "bytes": len(glb),
        }
    except (ValueError, struct.error, IndexError, OverflowError, KeyError) as error:
        return None, {"skipped": str(error)}


def convert_tree(source_root: Path, output_dir: Path, includes: set[str] | None = None, limit: int = 0) -> dict[str, Any]:
    mesh_root = source_root / "Assets" / "Mesh"
    if not mesh_root.is_dir():
        raise FileNotFoundError(f"Unity mesh folder not found: {mesh_root}")
    converted: list[dict[str, Any]] = []
    skipped: list[dict[str, str]] = []
    candidates = sorted(mesh_root.rglob("*.asset"))
    if includes:
        candidates = [path for path in candidates if path.name in includes or path.relative_to(mesh_root).as_posix() in includes]
    if limit > 0:
        candidates = candidates[:limit]
    for source_path in candidates:
        try:
            source_text = source_path.read_text(encoding="utf-8")
        except (OSError, UnicodeDecodeError) as error:
            skipped.append({"source": str(source_path), "reason": str(error)})
            continue
        glb, metadata = convert_mesh_text(source_text)
        if glb is None:
            skipped.append({"source": str(source_path.relative_to(source_root)), "reason": str(metadata.get("skipped", "unsupported"))})
            continue
        relative = source_path.relative_to(mesh_root).with_suffix(".glb")
        destination = output_dir / relative
        destination.parent.mkdir(parents=True, exist_ok=True)
        destination.write_bytes(glb)
        converted.append({
            "source": str(source_path.relative_to(source_root)),
            "output": str(destination.relative_to(output_dir)),
            **metadata,
        })
    output_dir.mkdir(parents=True, exist_ok=True)
    manifest = {
        "source_repository": "ShadowOsmium/COM-Zombies-2-Overhauled",
        "format": "glTF 2.0 binary",
        "converted_count": len(converted),
        "skipped_count": len(skipped),
        "converted": converted,
        "skipped": skipped,
    }
    (output_dir / "conversion_manifest.json").write_text(
        json.dumps(manifest, indent=2) + "\n", encoding="utf-8"
    )
    (output_dir / "ASSET_ATTRIBUTION.md").write_text(
        "Converted from COM-Zombies 2 Overhauled by ShadowOsmium. "
        "The source repository is licensed under MIT; retain its copyright and "
        "license notice when redistributing converted assets.\n",
        encoding="utf-8",
    )
    return manifest


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-root", type=Path, required=True, help="Root of the Unity source checkout")
    parser.add_argument("--output-dir", type=Path, required=True, help="Directory for converted GLB files")
    parser.add_argument("--include", action="append", default=[], help="Mesh filename or path relative to Assets/Mesh (repeatable)")
    parser.add_argument("--limit", type=int, default=0, help="Optional maximum number of mesh files to inspect")
    args = parser.parse_args()
    manifest = convert_tree(args.source_root, args.output_dir, set(args.include) or None, args.limit)
    print(
        f"Unity mesh conversion: {manifest['converted_count']} converted, "
        f"{manifest['skipped_count']} skipped."
    )
    return 0 if manifest["converted_count"] > 0 or args.limit == 0 else 1


if __name__ == "__main__":
    raise SystemExit(main())
