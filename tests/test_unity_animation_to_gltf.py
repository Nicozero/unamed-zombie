import importlib.util
import json
import math
import os
import struct
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
MODULE_PATH = ROOT / "tools" / "unity_animation_to_gltf.py"
SPEC = importlib.util.spec_from_file_location("unity_animation_to_gltf", MODULE_PATH)
CONVERTER = importlib.util.module_from_spec(SPEC)
assert SPEC.loader is not None
SPEC.loader.exec_module(CONVERTER)

from unity_skinned_mesh_export import _glb_document


class UnityAnimationToGltfTests(unittest.TestCase):
    def _make_base_glb(self, path: Path) -> None:
        gltf = {
            "asset": {"version": "2.0"},
            "scene": 0,
            "scenes": [{"nodes": [0]}],
            "nodes": [
                {"name": "AnimationRoot", "children": [1, 2]},
                {"name": "Mesh", "mesh": 0, "skin": 0},
                {"name": "Dummy_Root", "children": [3]},
                {"name": "Bone_Move01"},
            ],
            "meshes": [{"primitives": [{"attributes": {
                "POSITION": 0, "JOINTS_0": 1, "WEIGHTS_0": 2
            }, "indices": 3, "mode": 4}]}],
            "skins": [{"joints": [2, 3], "skeleton": 2, "inverseBindMatrices": 4}],
            "bufferViews": [],
            "accessors": [
                {"count": 3, "componentType": 5126, "type": "VEC3"},
                {"count": 3, "componentType": 5123, "type": "VEC4"},
                {"count": 3, "componentType": 5126, "type": "VEC4"},
                {"count": 3, "componentType": 5123, "type": "SCALAR"},
                {"count": 2, "componentType": 5126, "type": "MAT4"},
            ],
        }
        path.write_bytes(_glb_document(gltf, b""))

    def test_scalar_accessor_bounds_match_serialized_float32_values(self):
        gltf = {"bufferViews": [], "accessors": []}
        binary = bytearray()
        value = 1.5666667
        accessor_index = CONVERTER._append_accessor(
            gltf, binary, [value], 1, "SCALAR"
        )
        serialized_value = struct.unpack("<f", struct.pack("<f", value))[0]
        self.assertEqual(gltf["accessors"][accessor_index]["min"], [serialized_value])
        self.assertEqual(gltf["accessors"][accessor_index]["max"], [serialized_value])

    def test_converts_unity_transform_curves_to_gltf_cubic_tracks(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            mesh_glb = root / "base.glb"
            self._make_base_glb(mesh_glb)
            clip = root / "Assets" / "AnimationClip" / "7" / "01.anim"
            clip.parent.mkdir(parents=True)
            clip.write_text("""%YAML 1.1
--- !u!74 &7400000
AnimationClip:
  m_Name: 01
  serializedVersion: 6
  m_Legacy: 1
  m_RotationCurves:
  - curve:
      serializedVersion: 2
      m_Curve:
      - serializedVersion: 2
        time: 0
        value: {x: 0, y: 0, z: 0.7071068, w: 0.7071068}
        inSlope: {x: 0, y: 0, z: 0, w: 0}
        outSlope: {x: 0, y: 0, z: 0, w: 0}
        tangentMode: 0
      - serializedVersion: 2
        time: 0.5
        value: {x: 0, y: 0, z: 0.7071068, w: 0.7071068}
        inSlope: {x: 0, y: 0, z: 0, w: 0}
        outSlope: {x: 0, y: 0, z: 0, w: 0}
        tangentMode: 0
      m_PreInfinity: 2
      m_PostInfinity: 2
      m_RotationOrder: 4
    path: Dummy_Root
  m_PositionCurves:
  - curve:
      serializedVersion: 2
      m_Curve:
      - serializedVersion: 2
        time: 0
        value: {x: 1, y: 2, z: 3}
        inSlope: {x: 0, y: 0, z: 0}
        outSlope: {x: 0, y: 0, z: 0}
        tangentMode: 0
      - serializedVersion: 2
        time: 0.5
        value: {x: 2, y: 3, z: 4}
        inSlope: {x: 0, y: 0, z: 0}
        outSlope: {x: 0, y: 0, z: 0}
        tangentMode: 0
    path: Dummy_Root/Bone_Move01
  m_ScaleCurves: []
  m_CompressedRotationCurves: []
  m_EulerCurves: []
  m_FloatCurves: []
  m_PPtrCurves: []
  m_SampleRate: 30
  m_WrapMode: 2
  m_AnimationClipSettings:
    m_StartTime: 0
    m_StopTime: 1
    m_LoopTime: 0
  m_Events: []
""", encoding="utf-8")
            Path(str(clip) + ".meta").write_text(
                "guid: 0123456789abcdef0123456789abcdef\n", encoding="utf-8"
            )
            output = root / "animated.glb"
            report_path = root / "report.json"
            report = CONVERTER.convert_animation(mesh_glb, Path("Assets/AnimationClip/7/01.anim"), root, output, report_path)
            self.assertEqual(report["track_count"], 2)
            self.assertEqual(report["source_key_count"], 4)
            self.assertEqual(report["key_count"], 6)
            self.assertEqual(report["interpolation_counts"]["CUBICSPLINE"], 2)
            self.assertEqual(report["clip_wrap_mode"], 2)
            self.assertEqual(report["node_path_bindings"][0]["unity_path"], "Dummy_Root/Bone_Move01")
            self.assertTrue(output.is_file())

            gltf, binary = CONVERTER._read_glb(output)
            animation = gltf["animations"][0]
            self.assertEqual(animation["name"], "01")
            self.assertEqual(len(animation["channels"]), 2)
            rotation_channel = next(c for c in animation["channels"]
                                    if c["target"]["path"] == "rotation")
            rotation_sampler = animation["samplers"][rotation_channel["sampler"]]
            rotation_accessor = gltf["accessors"][rotation_sampler["output"]]
            self.assertEqual(rotation_accessor["count"], 9)
            self.assertEqual(gltf["accessors"][rotation_sampler["input"]]["max"], [1.0])
            rotation_view = gltf["bufferViews"][rotation_accessor["bufferView"]]
            first_rotation = struct.unpack_from(
                "<4f", binary, rotation_view["byteOffset"]
            )
            self.assertAlmostEqual(first_rotation[0], 0.0, places=6)
            self.assertAlmostEqual(first_rotation[1], 0.0, places=6)
            self.assertAlmostEqual(first_rotation[2], 0.0, places=6)
            self.assertAlmostEqual(first_rotation[3], 0.0, places=6)

            position_channel = next(c for c in animation["channels"]
                                    if c["target"]["path"] == "translation")
            position_sampler = animation["samplers"][position_channel["sampler"]]
            position_accessor = gltf["accessors"][position_sampler["output"]]
            position_view = gltf["bufferViews"][position_accessor["bufferView"]]
            first_position = struct.unpack_from(
                "<3f", binary, position_view["byteOffset"] + 12
            )
            self.assertEqual(first_position, (1.0, 2.0, -3.0))

    def test_duplicate_transform_paths_keep_first_hierarchy_match(self):
        gltf = {
            "asset": {"version": "2.0", "extras": {"unityAnimationRootNode": 0}},
            "nodes": [
                {"name": "SceneRoot", "children": [1, 2]},
                {"name": "Channel", "children": [3]},
                {"name": "Channel", "children": [4]},
                {"name": "Light", "children": [5]},
                {"name": "Light", "children": [6]},
                {"name": "Point light"},
                {"name": "Point light"},
            ],
        }
        paths = CONVERTER._node_path_map(gltf)
        self.assertEqual(paths["SceneRoot/Channel/Light/Point light"], 5)

    def test_empty_unity_path_targets_animation_root_node(self):
        gltf = {
            "asset": {"version": "2.0", "extras": {"unityAnimationRootNode": 0}},
            "nodes": [{"name": "AnimatedRoot", "children": [1]}, {"name": "Child"}],
        }
        paths = CONVERTER._node_path_map(gltf)
        self.assertEqual(paths["AnimatedRoot"], 0)
        self.assertEqual(paths[""], 0)
        clip_text = """--- !u!74 &7400000
AnimationClip:
  m_Name: RootCurve
  m_PositionCurves:
  - curve:
      m_Curve:
      - serializedVersion: 2
        time: 0
        value: {x: 0, y: 0, z: 0}
    path:
"""
        curves = CONVERTER._parse_curve_records(
            clip_text, "m_PositionCurves", "translation"
        )
        self.assertEqual(len(curves), 1)
        self.assertEqual(curves[0]["path"], "")

    def test_empty_unity_path_is_not_assumed_to_be_skinned_skeleton_root(self):
        gltf = {
            "asset": {"version": "2.0"},
            "nodes": [{"name": "SkinRoot"}],
            "skins": [{"skeleton": 0, "joints": [0]}],
        }
        paths = CONVERTER._node_path_map(gltf)
        self.assertEqual(paths["SkinRoot"], 0)
        self.assertNotIn("", paths)

    def test_skips_explicitly_empty_transform_curves(self):
        clip_text = """--- !u!74 &7400000
AnimationClip:
  m_Name: EmptyCurve
  m_RotationCurves:
  - curve:
      m_Curve: []
    path: Dummy_Root
  m_PositionCurves: []
  m_ScaleCurves: []
"""
        self.assertEqual(
            CONVERTER._parse_curve_records(clip_text, "m_RotationCurves", "rotation"),
            [],
        )

    def test_rejects_animation_curve_without_matching_skeleton_path(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            mesh_glb = root / "base.glb"
            self._make_base_glb(mesh_glb)
            clip = root / "Missing.anim"
            clip.write_text("""--- !u!74 &7400000
AnimationClip:
  m_Name: Missing
  m_RotationCurves:
  - curve:
      m_Curve:
      - serializedVersion: 2
        time: 0
        value: {x: 0, y: 0, z: 0, w: 1}
    path: Not/In/Skeleton
  m_PositionCurves: []
  m_ScaleCurves: []
  m_CompressedRotationCurves: []
  m_EulerCurves: []
  m_FloatCurves: []
  m_PPtrCurves: []
  m_SampleRate: 30
  m_AnimationClipSettings:
    m_StartTime: 0
    m_StopTime: 1
  m_Events: []
""", encoding="utf-8")
            with self.assertRaisesRegex(ValueError, "no matching glTF joint node"):
                CONVERTER.convert_animation(
                    mesh_glb, clip, root, root / "out.glb", root / "report.json"
                )


if __name__ == "__main__":
    unittest.main()
