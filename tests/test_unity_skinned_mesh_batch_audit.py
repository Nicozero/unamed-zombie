import importlib.util
import json
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
MODULE_PATH = ROOT / "tools" / "unity_skinned_mesh_batch_audit.py"
SPEC = importlib.util.spec_from_file_location("unity_skinned_mesh_batch_audit", MODULE_PATH)
AUDIT = importlib.util.module_from_spec(SPEC)
assert SPEC.loader is not None
SPEC.loader.exec_module(AUDIT)


class UnitySkinnedMeshBatchAuditTests(unittest.TestCase):
    def test_summarizes_matches_mismatches_errors_and_unreferenced_meshes(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            inventory_path = root / "inventory.json"
            inventory_path.write_text(json.dumps({
                "meshes": [
                    {
                        "source": "Assets/Mesh/Good.asset",
                        "vertex_count": 10,
                        "renderer_references": [{
                            "scene_or_prefab": "Assets/Prefab/Good.prefab",
                            "component_file_id": "100",
                            "bone_reference_count": 2,
                        }],
                    },
                    {
                        "source": "Assets/Mesh/Bad.asset",
                        "vertex_count": 20,
                        "renderer_references": [{
                            "scene_or_prefab": "Assets/Prefab/Bad.prefab",
                            "component_file_id": "200",
                            "bone_reference_count": 3,
                        }],
                    },
                    {
                        "source": "Assets/Mesh/Broken.asset",
                        "vertex_count": 30,
                        "renderer_references": [{
                            "scene_or_prefab": "Assets/Prefab/Broken.prefab",
                            "component_file_id": "300",
                            "bone_reference_count": 4,
                        }],
                    },
                    {
                        "source": "Assets/Mesh/Unreferenced.asset",
                        "vertex_count": 40,
                        "renderer_references": [],
                    },
                ]
            }), encoding="utf-8")

            def fake_report(_root, mesh, _renderer, renderer_component_file_id=None):
                if mesh.endswith("Broken.asset"):
                    raise ValueError("missing bind pose")
                matched = mesh.endswith("Good.asset")
                return {
                    "bind_pose_matrix_audit": {
                        "matches_inverse_joint_global_times_mesh_global": matched,
                        "max_abs_error": 0.000001 if matched else 0.2,
                    },
                    "vertex": {
                        "streams": [{"stream": 0, "stride": 40, "byte_length": 400, "base_offset": 0}],
                        "channels": [{}, {}, {"stream": 1, "offset": 0, "format": 2, "dimension": 4}],
                    },
                    "skin": {"active_joint_indices": [0]},
                    "joint_order": ["Root"],
                }

            with patch.object(AUDIT, "build_pilot_report", side_effect=fake_report):
                result = AUDIT.audit_inventory(root, inventory_path)

            self.assertEqual(result["source_mesh_count"], 4)
            self.assertEqual(result["renderer_reference_count"], 3)
            self.assertEqual(result["bind_pose_match_count"], 1)
            self.assertEqual(result["bind_pose_mismatch_count"], 1)
            self.assertEqual(result["audit_error_count"], 1)
            self.assertEqual(result["unreferenced_mesh_count"], 1)
            self.assertEqual(result["best_conversion_candidates"][0]["source_mesh"], "Assets/Mesh/Good.asset")


if __name__ == "__main__":
    unittest.main()
