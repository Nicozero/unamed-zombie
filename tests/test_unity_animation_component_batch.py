import importlib.util
import sys
import unittest
from pathlib import Path
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
MODULE_PATH = ROOT / "tools" / "unity_animation_component_batch.py"
SPEC = importlib.util.spec_from_file_location("unity_animation_component_batch", MODULE_PATH)
BATCH = importlib.util.module_from_spec(SPEC)
assert SPEC.loader is not None
SPEC.loader.exec_module(BATCH)


class UnityAnimationComponentBatchTests(unittest.TestCase):
    def test_builds_rooted_hierarchy_from_animation_gameobject(self):
        identity = [[1.0 if row == col else 0.0 for col in range(4)] for row in range(4)]
        child = [[1.0 if row == col else 0.0 for col in range(4)] for row in range(4)]
        child[1][3] = 2.0
        globals_by_id = {"10": identity, "20": child, "30": identity}
        names = {"10": "AnimatedRoot", "20": "Arm", "30": "Outside"}
        mapping = {"100": "10", "200": "20", "300": "30"}
        parents = {"10": None, "20": "10", "30": None}
        with patch.object(BATCH, "_transform_matrices", return_value=(globals_by_id, names, mapping)), \
             patch.object(BATCH, "_transform_parent_map", return_value=parents), \
             patch.object(BATCH, "_matrix_to_trs", side_effect=lambda matrix: ([matrix[0][3], matrix[1][3], matrix[2][3]], [0, 0, 0, 1], [1, 1, 1])):
            gltf = BATCH.build_component_skeleton("ignored", "100")
        nodes = gltf["nodes"]
        self.assertEqual(gltf["asset"]["extras"]["unityAnimationRootNode"], 1)
        self.assertEqual(nodes[1]["name"], "AnimatedRoot")
        self.assertEqual(nodes[1]["children"], [2])
        self.assertEqual(nodes[2]["name"], "Arm")
        self.assertEqual(nodes[2]["translation"], [0.0, 2.0, 0.0])
        self.assertNotIn("Outside", [node["name"] for node in nodes])

    def test_rejects_animation_gameobject_without_transform(self):
        with patch.object(BATCH, "_transform_matrices", return_value=({}, {}, {})):
            with self.assertRaisesRegex(ValueError, "has no Transform"):
                BATCH.build_component_skeleton("ignored", "999")


if __name__ == "__main__":
    unittest.main()
