import importlib.util
import json
import sys
import tempfile
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))

MODULE_PATH = ROOT / "tools" / "unity_skeleton_to_gltf.py"
SPEC = importlib.util.spec_from_file_location("unity_skeleton_to_gltf", MODULE_PATH)
SKELETON = importlib.util.module_from_spec(SPEC)
assert SPEC.loader is not None
SPEC.loader.exec_module(SKELETON)

ANIMATION_MODULE_PATH = ROOT / "tools" / "unity_animation_to_gltf.py"
ANIMATION_SPEC = importlib.util.spec_from_file_location(
    "unity_animation_to_gltf", ANIMATION_MODULE_PATH
)
ANIMATION = importlib.util.module_from_spec(ANIMATION_SPEC)
assert ANIMATION_SPEC.loader is not None
ANIMATION_SPEC.loader.exec_module(ANIMATION)


PREFAB = """--- !u!1 &100
GameObject:
  m_Name: Clown
--- !u!4 &101
Transform:
  m_GameObject: {fileID: 100}
  m_LocalPosition: {x: 0, y: 0, z: 0}
  m_LocalRotation: {x: 0, y: 0, z: 0, w: 1}
  m_LocalScale: {x: 1, y: 1, z: 1}
  m_Father: {fileID: 0}
--- !u!1 &200
GameObject:
  m_Name: Bip01
--- !u!4 &201
Transform:
  m_GameObject: {fileID: 200}
  m_LocalPosition: {x: 0, y: 0.27838135, z: 0}
  m_LocalRotation: {x: -0.5, y: 0.5, z: 0.5, w: 0.5}
  m_LocalScale: {x: 1, y: 1, z: 1}
  m_Father: {fileID: 101}
--- !u!1 &300
GameObject:
  m_Name: Bip01 Footsteps
--- !u!4 &301
Transform:
  m_GameObject: {fileID: 300}
  m_LocalPosition: {x: 0, y: 0, z: 0}
  m_LocalRotation: {x: 0, y: 0, z: 0, w: 1}
  m_LocalScale: {x: 1, y: 1, z: 1}
  m_Father: {fileID: 201}
--- !u!1 &400
GameObject:
  m_Name: Bip01 Head
--- !u!4 &401
Transform:
  m_GameObject: {fileID: 400}
  m_LocalPosition: {x: 0, y: 1, z: 0}
  m_LocalRotation: {x: 0, y: 0, z: 0, w: 1}
  m_LocalScale: {x: 1, y: 1, z: 1}
  m_Father: {fileID: 201}
--- !u!1 &500
GameObject:
  m_Name: Unrelated
--- !u!4 &501
Transform:
  m_GameObject: {fileID: 500}
  m_LocalPosition: {x: 0, y: 0, z: 0}
  m_LocalRotation: {x: 0, y: 0, z: 0, w: 1}
  m_LocalScale: {x: 1, y: 1, z: 1}
  m_Father: {fileID: 101}
--- !u!137 &900
SkinnedMeshRenderer:
  m_Bones:
  - {fileID: 201}
  - {fileID: 401}
  m_RootBone: {fileID: 201}
"""


def read_glb(path: Path) -> dict:
    data = path.read_bytes()
    json_length = int.from_bytes(data[12:16], "little")
    return json.loads(data[20:20 + json_length].decode("utf-8"))


class UnitySkeletonToGltfTests(unittest.TestCase):
    def test_exports_only_root_bone_descendants_and_exposes_animation_root(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            renderer = root / "Assets" / "PrefabInstance" / "Clown.prefab"
            renderer.parent.mkdir(parents=True)
            renderer.write_text(PREFAB, encoding="utf-8")
            output = root / "Zombie_Clown_Rig.glb"
            report_path = root / "Zombie_Clown_Rig.json"

            report = SKELETON.export_skeleton(
                root,
                "Assets/PrefabInstance/Clown.prefab",
                "900",
                output,
                report_path,
            )
            gltf = read_glb(output)
            root_index = gltf["asset"]["extras"]["unityAnimationRootNode"]
            self.assertEqual(gltf["nodes"][root_index]["name"], "Bip01")
            self.assertEqual(report["root_bone_name"], "Bip01")
            self.assertEqual(report["transform_node_count"], 3)
            names = [node.get("name") for node in gltf["nodes"]]
            self.assertIn("Bip01 Footsteps", names)
            self.assertIn("Bip01 Head", names)
            self.assertNotIn("Unrelated", names)
            self.assertTrue(all("matrix" not in node for node in gltf["nodes"]))

            paths = ANIMATION._node_path_map(gltf)
            self.assertIn("Bip01", paths)
            self.assertIn("Bip01/Bip01 Footsteps", paths)
            self.assertIn("Bip01/Bip01 Head", paths)

    def test_rejects_unknown_renderer_component(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            renderer = root / "Assets" / "PrefabInstance" / "Clown.prefab"
            renderer.parent.mkdir(parents=True)
            renderer.write_text(PREFAB, encoding="utf-8")
            with self.assertRaisesRegex(ValueError, "expected one SkinnedMeshRenderer"):
                SKELETON.export_skeleton(
                    root,
                    "Assets/PrefabInstance/Clown.prefab",
                    "999",
                    root / "rig.glb",
                    root / "rig.json",
                )


if __name__ == "__main__":
    unittest.main()
