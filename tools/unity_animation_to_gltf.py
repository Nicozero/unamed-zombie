#!/usr/bin/env python3
"""Attach a Unity legacy AnimationClip to an animation-compatible skinned GLB."""
from __future__ import annotations

import argparse
import json
import math
import re
import struct
from pathlib import Path
from typing import Any

from unity_animation_inventory import parse_animation_clip, _top_level_section
from unity_skinned_mesh_export import _glb_document, _validate_glb

TRANSFORM_CURVES = {
    "m_PositionCurves": ("translation", "VEC3"),
    "m_RotationCurves": ("rotation", "VEC4"),
    "m_ScaleCurves": ("scale", "VEC3"),
}
UNSUPPORTED_CURVES = (
    "m_CompressedRotationCurves",
    "m_EulerCurves",
    "m_FloatCurves",
    "m_PPtrCurves",
)


def _mapping_values(text: str) -> dict[str, float]:
    return {
        key: float(value)
        for key, value in re.findall(r"([xyzw]):\s*([-+0-9.eE]+)", text)
    }


def _convert_value(value: dict[str, float], target_path: str, normalize: bool) -> list[float]:
    if target_path == "rotation":
        result = [-value["x"], -value["y"], value["z"], value["w"]]
        if normalize:
            length = math.sqrt(sum(component * component for component in result))
            if length < 1e-10:
                raise ValueError("rotation curve contains a zero-length quaternion")
            result = [component / length for component in result]
        return result
    if target_path == "translation":
        return [value["x"], value["y"], -value["z"]]
    return [value["x"], value["y"], value["z"]]


def _parse_curve_records(text: str, field: str, target_path: str) -> list[dict[str, Any]]:
    block = _top_level_section(text, field)
    if not block or block.strip() == "[]":
        return []
    records = re.split(r"(?m)^  - curve:\s*$", block)[1:]
    curves = []
    for record_index, record in enumerate(records):
        path_match = re.search(r"(?m)^    path:\s*(.*)$", record)
        # An empty Unity path targets the Animation component GameObject.
        path = path_match.group(1).strip() if path_match else ""
        if path_match is None:
            raise ValueError(f"{field} curve {record_index} has no transform path field")
        curve_match = re.search(
            r"(?ms)^      m_Curve:[ \t]*(.*?)(?=^      m_PreInfinity:|^      m_PostInfinity:|^      m_RotationOrder:|^    path:|\Z)",
            record,
        )
        if not curve_match:
            raise ValueError(f"{field} curve {path!r} has no m_Curve key list")
        curve_keys_text = curve_match.group(1).strip()
        if curve_keys_text in ("", "[]"):
            continue
        key_matches = list(re.finditer(
            r"(?m)^        time:\s*([-+0-9.eE]+)\s*$",
            curve_keys_text,
        ))
        if not key_matches:
            raise ValueError(f"{field} curve {path!r} has malformed non-empty key data")
        keys = []
        for key_index, match in enumerate(key_matches):
            end = key_matches[key_index + 1].start() if key_index + 1 < len(key_matches) else len(curve_keys_text)
            key_text = curve_keys_text[match.start():end]
            value_match = re.search(r"(?m)^        value:\s*\{([^}]+)\}", key_text)
            if not value_match:
                raise ValueError(f"{field} curve {path!r} key {key_index} has no vector value")
            raw_value = _mapping_values(value_match.group(1))
            expected_fields = {"x", "y", "z", "w"} if target_path == "rotation" else {"x", "y", "z"}
            if not expected_fields.issubset(raw_value):
                raise ValueError(f"{field} curve {path!r} key {key_index} has incomplete vector data")
            in_match = re.search(r"(?m)^        inSlope:\s*\{([^}]+)\}", key_text)
            out_match = re.search(r"(?m)^        outSlope:\s*\{([^}]+)\}", key_text)
            weighted_match = re.search(r"(?m)^        weightedMode:\s*(\d+)", key_text)
            tangent_match = re.search(r"(?m)^        tangentMode:\s*(\d+)", key_text)
            weighted_mode = int(weighted_match.group(1)) if weighted_match else 0
            if weighted_mode:
                raise ValueError(
                    f"{field} curve {path!r} uses weighted tangents which this GLB pilot does not support"
                )
            value = _convert_value(raw_value, target_path, normalize=target_path == "rotation")
            in_slope = _convert_value(
                _mapping_values(in_match.group(1)) if in_match else {key: 0.0 for key in expected_fields},
                target_path,
                normalize=False,
            )
            out_slope = _convert_value(
                _mapping_values(out_match.group(1)) if out_match else {key: 0.0 for key in expected_fields},
                target_path,
                normalize=False,
            )
            keys.append({
                "time": float(match.group(1)),
                "value": value,
                "in_slope": in_slope,
                "out_slope": out_slope,
                "tangent_mode": int(tangent_match.group(1)) if tangent_match else 0,
                "has_tangents": in_match is not None and out_match is not None,
            })
        if not keys:
            raise ValueError(f"{field} curve {path!r} has no keyframes")
        keys.sort(key=lambda item: item["time"])
        times = [key["time"] for key in keys]
        if any(times[index] >= times[index + 1] for index in range(len(times) - 1)):
            raise ValueError(f"{field} curve {path!r} has duplicate or unsorted key times")
        curves.append({"path": path, "target_path": target_path, "type": "VEC4" if target_path == "rotation" else "VEC3", "keys": keys})
    return curves


def _read_glb(path: Path) -> tuple[dict[str, Any], bytearray]:
    data = path.read_bytes()
    if len(data) < 20:
        raise ValueError(f"GLB is too short: {path}")
    magic, version, total_length = struct.unpack_from("<4sII", data, 0)
    if magic != b"glTF" or version != 2 or total_length != len(data):
        raise ValueError(f"invalid GLB 2.0 header: {path}")
    offset = 12
    gltf = None
    binary = b""
    while offset < len(data):
        length, chunk_type = struct.unpack_from("<I4s", data, offset)
        offset += 8
        chunk = data[offset:offset + length]
        if len(chunk) != length:
            raise ValueError("truncated GLB chunk")
        offset += length
        if chunk_type == b"JSON":
            gltf = json.loads(chunk.decode("utf-8").rstrip(" \x00"))
        elif chunk_type == b"BIN\x00":
            binary = chunk
    if gltf is None:
        raise ValueError("GLB has no JSON chunk")
    declared_length = gltf.get("buffers", [{}])[0].get("byteLength", len(binary))
    return gltf, bytearray(binary[:declared_length])


def _node_path_map(gltf: dict[str, Any]) -> dict[str, int]:
    skins = gltf.get("skins", [])
    if skins:
        if len(skins) != 1:
            raise ValueError("animation pilot supports exactly one glTF skin")
        root = skins[0].get("skeleton")
        if root is None:
            raise ValueError("glTF skin does not identify a skeleton root")
    else:
        extras = gltf.get("asset", {}).get("extras", {})
        root = extras.get("unityAnimationRootNode")
        if root is None:
            scene_index = gltf.get("scene", 0)
            scenes = gltf.get("scenes", [])
            if scene_index >= len(scenes) or len(scenes[scene_index].get("nodes", [])) != 1:
                raise ValueError("skeleton-only GLB must identify one animation root node")
            root = scenes[scene_index]["nodes"][0]
    nodes = gltf.get("nodes", [])
    paths: dict[str, int] = {}
    visiting: set[int] = set()

    def visit(node_index: int, prefix: str) -> None:
        if node_index in visiting:
            raise ValueError(f"cycle in glTF joint hierarchy at node {node_index}")
        if node_index < 0 or node_index >= len(nodes):
            raise ValueError(f"glTF child node index {node_index} is out of range")
        visiting.add(node_index)
        node = nodes[node_index]
        name = str(node.get("name", ""))
        full_path = f"{prefix}/{name}" if prefix else name
        # Unity animation bindings address Transforms by name path. When a
        # hierarchy contains duplicate sibling names, that path is ambiguous;
        # preserve the first node in source hierarchy traversal order, matching
        # Unity's first-match path lookup rather than rejecting the whole clip.
        paths.setdefault(full_path, node_index)
        for child in node.get("children", []):
            visit(child, full_path)
        visiting.remove(node_index)

    visit(root, "")
    # Skeleton-only batch rigs explicitly carry the component GameObject as
    # unityAnimationRootNode. A skinned pilot instead roots at the skin skeleton,
    # which is not proven to be the Animation component GameObject.
    if not skins:
        if "" in paths:
            raise ValueError("animation hierarchy unexpectedly contains an empty node path")
        paths[""] = root
    return paths


def _is_constant_curve(curve: dict[str, Any], tolerance: float = 1e-6) -> bool:
    keys = curve.get("keys", [])
    if len(keys) < 2:
        return True
    first_value = keys[0]["value"]
    for key in keys[1:]:
        if any(abs(float(value) - float(first)) > tolerance
               for value, first in zip(key["value"], first_value)):
            return False
    for key in keys:
        for slope_name in ("in_slope", "out_slope"):
            for component in key.get(slope_name, []):
                if abs(float(component)) > tolerance:
                    return False
    return True


def _append_accessor(
    gltf: dict[str, Any],
    binary: bytearray,
    values: list[float],
    count: int,
    accessor_type: str,
) -> int:
    while len(binary) % 4:
        binary.append(0)
    payload = struct.pack("<" + "f" * len(values), *values)
    # glTF accessor bounds must describe the serialized float32 values, not
    # the higher-precision Python floats used before packing.
    serialized_values = struct.unpack("<" + "f" * len(values), payload)
    offset = len(binary)
    binary.extend(payload)
    view_index = len(gltf.setdefault("bufferViews", []))
    gltf["bufferViews"].append({
        "buffer": 0,
        "byteOffset": offset,
        "byteLength": len(payload),
    })
    accessor_index = len(gltf.setdefault("accessors", []))
    accessor: dict[str, Any] = {
        "bufferView": view_index,
        "componentType": 5126,
        "count": count,
        "type": accessor_type,
    }
    if accessor_type == "SCALAR" and count:
        accessor["min"] = [min(serialized_values)]
        accessor["max"] = [max(serialized_values)]
    gltf["accessors"].append(accessor)
    return accessor_index


def _validate_skeleton_animation_glb(data: bytes, expected_track_count: int) -> dict[str, Any]:
    if len(data) < 20:
        raise ValueError("animated skeleton GLB is shorter than its header")
    magic, version, declared_length = struct.unpack_from("<4sII", data, 0)
    if magic != b"glTF" or version != 2 or declared_length != len(data):
        raise ValueError("invalid animated skeleton GLB header")
    json_length, json_type = struct.unpack_from("<I4s", data, 12)
    if json_type != b"JSON":
        raise ValueError("animated skeleton GLB has no JSON chunk")
    gltf = json.loads(data[20:20 + json_length].decode("utf-8"))
    animations = gltf.get("animations", [])
    if len(animations) != 1:
        raise ValueError("animated skeleton GLB must contain exactly one animation")
    channels = animations[0].get("channels", [])
    if len(channels) != expected_track_count:
        raise ValueError("animated skeleton GLB channel count does not match source curves")
    nodes = gltf.get("nodes", [])
    for channel in channels:
        target = channel.get("target", {})
        node_index = target.get("node", -1)
        if node_index < 0 or node_index >= len(nodes):
            raise ValueError("animation channel targets an invalid skeleton node")
        if "matrix" in nodes[node_index]:
            raise ValueError("animated skeleton node must use TRS properties, not matrix")
    root = gltf.get("asset", {}).get("extras", {}).get("unityAnimationRootNode")
    if root is None or root < 0 or root >= len(nodes):
        raise ValueError("animated skeleton GLB has no valid Unity animation root node")
    return {
        "glb_bytes": len(data),
        "animation_count": len(animations),
        "track_count": len(channels),
        "node_count": len(nodes),
        "animation_root_node": root,
        "has_skin": False,
        "animation_channels_valid": True,
    }


def convert_animation(
    mesh_glb: Path,
    clip_path: Path,
    source_root: Path,
    output_glb: Path,
    report_path: Path,
    allow_unbound_curves: bool = False,
) -> dict[str, Any]:
    source_root = source_root.expanduser().resolve()
    clip_path = clip_path.expanduser()
    if not clip_path.is_absolute():
        clip_path = source_root / clip_path
    clip_path = clip_path.resolve()
    clip_text = clip_path.read_text(encoding="utf-8", errors="replace")
    metadata = parse_animation_clip(clip_path, source_root)
    for field in UNSUPPORTED_CURVES:
        if _top_level_section(clip_text, field).strip() not in ("", "[]"):
            raise ValueError(f"animation pilot does not support non-empty {field}")
    curves = []
    for field, (target_path, _accessor_type) in TRANSFORM_CURVES.items():
        curves.extend(_parse_curve_records(clip_text, field, target_path))
    if not curves:
        raise ValueError("animation clip contains no supported transform curves")

    clip_wrap_mode = metadata.get("clip_wrap_mode")
    is_looping = clip_wrap_mode == 2 or bool(metadata.get("loop_time"))
    for curve in curves:
        curve["source_key_count"] = len(curve["keys"])
    source_key_count = sum(curve["source_key_count"] for curve in curves)
    duration = metadata.get("duration")
    if duration is not None:
        for curve in curves:
            keys = curve["keys"]
            if duration > keys[-1]["time"] + 1e-7:
                terminal = dict(keys[0] if is_looping else keys[-1])
                terminal["time"] = duration
                if not is_looping:
                    terminal["in_slope"] = [0.0] * len(terminal["value"])
                    terminal["out_slope"] = [0.0] * len(terminal["value"])
                keys.append(terminal)

    gltf, binary = _read_glb(mesh_glb)
    node_paths = _node_path_map(gltf)
    channels = []
    samplers = []
    time_accessors: dict[tuple[float, ...], int] = {}
    bound_paths = []
    unbound_curves = []
    unbound_key_count = 0
    constant_curve_count = 0
    animated_curve_count = 0
    animated_paths: set[str] = set()
    seen_targets: set[tuple[int, str]] = set()
    interpolation_counts: dict[str, int] = {"CUBICSPLINE": 0, "LINEAR": 0}
    total_keys = 0
    for curve in curves:
        path = curve["path"]
        if path not in node_paths:
            if not allow_unbound_curves:
                raise ValueError(f"Unity animation path {path!r} has no matching glTF joint node")
            unbound_curves.append({
                "unity_path": path,
                "target_path": curve["target_path"],
                "source_key_count": curve["source_key_count"],
            })
            unbound_key_count += curve["source_key_count"]
            continue
        node_index = node_paths[path]
        target_path = curve["target_path"]
        if _is_constant_curve(curve):
            constant_curve_count += 1
        else:
            animated_curve_count += 1
            animated_paths.add(path)
        target_key = (node_index, target_path)
        if target_key in seen_targets:
            raise ValueError(f"duplicate animation track for {path!r} {target_path}")
        seen_targets.add(target_key)
        keys = curve["keys"]
        times = tuple(key["time"] for key in keys)
        if times not in time_accessors:
            time_accessors[times] = _append_accessor(
                gltf, binary, list(times), len(times), "SCALAR"
            )
        input_accessor = time_accessors[times]
        use_cubic = all(key["has_tangents"] for key in keys)
        interpolation = "CUBICSPLINE" if use_cubic else "LINEAR"
        output_values: list[float] = []
        for key in keys:
            if use_cubic:
                output_values.extend(key["in_slope"])
            output_values.extend(key["value"])
            if use_cubic:
                output_values.extend(key["out_slope"])
        accessor_type = curve["type"]
        output_count = len(keys) * (3 if use_cubic else 1)
        output_accessor = _append_accessor(
            gltf, binary, output_values, output_count, accessor_type
        )
        sampler_index = len(samplers)
        samplers.append({
            "input": input_accessor,
            "output": output_accessor,
            "interpolation": interpolation,
        })
        channels.append({
            "sampler": sampler_index,
            "target": {"node": node_index, "path": target_path},
        })
        interpolation_counts[interpolation] += 1
        total_keys += len(keys)
        bound_paths.append({
            "unity_path": path,
            "gltf_node": node_index,
            "target_path": target_path,
            "key_count": len(keys),
            "interpolation": interpolation,
        })

    clip_wrap_match = re.search(r"(?m)^  m_WrapMode:\s*(-?\d+)\s*$", clip_text)
    animation = {
        "name": metadata["name"],
        "samplers": samplers,
        "channels": channels,
        "extras": {
            "unity_source": metadata["source"],
            "unity_guid": metadata["guid"],
            "unity_legacy": metadata["legacy"],
            "unity_wrap_mode": int(clip_wrap_match.group(1)) if clip_wrap_match else None,
            "unity_loop_time": metadata["loop_time"],
            "unity_sample_rate": metadata["sample_rate"],
            "unity_start_time": metadata["start_time"],
            "unity_stop_time": metadata["stop_time"],
            "unity_events": metadata["events"],
            "unity_unbound_curves": unbound_curves,
            "unity_constant_curve_count": constant_curve_count,
            "unity_animated_curve_count": animated_curve_count,
        },
    }
    gltf.setdefault("animations", []).append(animation)
    if not gltf.get("buffers"):
        gltf["buffers"] = [{"byteLength": 0}]
    gltf["buffers"][0]["byteLength"] = len(binary)
    output = _glb_document(gltf, bytes(binary))
    if gltf.get("skins"):
        position_accessor = gltf["accessors"][gltf["meshes"][0]["primitives"][0]["attributes"]["POSITION"]]
        joint_count = len(gltf["skins"][0]["joints"])
        validation = _validate_glb(output, position_accessor["count"], joint_count)
    else:
        validation = _validate_skeleton_animation_glb(output, len(channels))
    output_glb.parent.mkdir(parents=True, exist_ok=True)
    output_glb.write_bytes(output)
    report = {
        "source_clip": metadata["source"],
        "clip_guid": metadata["guid"],
        "clip_name": metadata["name"],
        "duration": metadata["duration"],
        "sample_rate": metadata["sample_rate"],
        "clip_wrap_mode": int(clip_wrap_match.group(1)) if clip_wrap_match else None,
        "loop_time": metadata["loop_time"],
        "event_count": metadata["event_count"],
        "events": metadata["events"],
        "track_count": len(channels),
        "source_curve_count": len(curves),
        "source_key_count": source_key_count,
        "key_count": total_keys,
        "unbound_curve_count": len(unbound_curves),
        "unbound_key_count": unbound_key_count,
        "constant_curve_count": constant_curve_count,
        "animated_curve_count": animated_curve_count,
        "animated_path_count": len(animated_paths),
        "animated_paths": sorted(animated_paths),
        "unbound_curves": unbound_curves,
        "allow_unbound_curves": allow_unbound_curves,
        "interpolation_counts": interpolation_counts,
        "node_path_bindings": bound_paths,
        "glb_validation": validation,
        "output": output_glb.as_posix(),
    }
    report_path.parent.mkdir(parents=True, exist_ok=True)
    report_path.write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    return report


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source-root", required=True, type=Path)
    parser.add_argument("--mesh-glb", required=True, type=Path)
    parser.add_argument("--clip", required=True, help="Unity .anim path relative to source root")
    parser.add_argument("--output", required=True, type=Path)
    parser.add_argument("--report", required=True, type=Path)
    parser.add_argument("--allow-unbound-curves", action="store_true", help="Skip curves for transforms absent from the selected prefab and record them in the report")
    args = parser.parse_args()
    result = convert_animation(
        args.mesh_glb,
        Path(args.clip),
        args.source_root,
        args.output,
        args.report,
        args.allow_unbound_curves,
    )
    print(
        f"Converted Unity clip {result['clip_name']}: {result['track_count']} tracks, "
        f"{result['key_count']} keys, {result['event_count']} events."
    )
    print(f"Wrote {args.output}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
