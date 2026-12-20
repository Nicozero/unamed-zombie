import importlib.util
import json
import sys
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))
MODULE_PATH = ROOT / "tools" / "unity_skinned_mesh_batch_export.py"
SPEC = importlib.util.spec_from_file_location("unity_skinned_mesh_batch_export", MODULE_PATH)
EXPORT = importlib.util.module_from_spec(SPEC)
assert SPEC.loader is not None
SPEC.loader.exec_module(EXPORT)


class UnitySkinnedMeshBatchExportTests(unittest.TestCase):
    def test_exports_unique_mesh_rig_variants_and_prefers_prefab_reference(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            audit_path = root / "audit.json"
            audit_path.write_text(json.dumps({
                "renderer_reference_count": 4,
                "results": [
                    {
                        "source_mesh": "Assets/Mesh/Good.asset",
                        "status": "bind_pose_match",
                        "joint_order": ["Root", "Bone"],
                        "renderer": "Assets/Scene/Good.unity",
                        "renderer_component_file_id": "100",
                    },
                    {
                        "source_mesh": "Assets/Mesh/Good.asset",
                        "status": "bind_pose_match",
                        "joint_order": ["Root", "Bone"],
                        "renderer": "Assets/PrefabInstance/Good.prefab",
                        "renderer_component_file_id": "101",
                    },
                    {
                        "source_mesh": "Assets/Mesh/Variant.asset",
                        "status": "bind_pose_match",
                        "joint_order": ["Root", "BoneA"],
                        "renderer": "Assets/PrefabInstance/VariantA.prefab",
                        "renderer_component_file_id": "201",
                    },
                    {
                        "source_mesh": "Assets/Mesh/Variant.asset",
                        "status": "bind_pose_match",
                        "joint_order": ["Root", "BoneB"],
                        "renderer": "Assets/PrefabInstance/VariantB.prefab",
                        "renderer_component_file_id": "202",
                    },
                    {
                        "source_mesh": "Assets/Mesh/Rejected.asset",
                        "status": "bind_pose_mismatch",
                        "joint_order": ["Root"],
                        "renderer": "Assets/PrefabInstance/Rejected.prefab",
                        "renderer_component_file_id": "301",
                    },
                ],
            }), encoding="utf-8")

            output_dir = root / "output"
            report_dir = root / "reports"
            manifest_path = root / "manifest.json"
            with patch.object(EXPORT, "export_mesh", return_value={
                "vertex_count": 12, "joint_count": 2, "primitive_count": 1
            }) as mocked_export:
                manifest = EXPORT.export_batch(
                    root,
                    audit_path,
                    output_dir,
                    report_dir,
                    manifest_path,
                    skip_meshes=set(),
                )

            self.assertEqual(manifest["candidate_rig_variant_count"], 3)
            self.assertEqual(manifest["export_count"], 3)
            self.assertEqual(manifest["failure_count"], 0)
            self.assertEqual(mocked_export.call_count, 3)
            first_call = mocked_export.call_args_list[0].args
            self.assertEqual(first_call[1], "Assets/Mesh/Good.asset")
            self.assertEqual(first_call[2], "Assets/PrefabInstance/Good.prefab")
            self.assertEqual(first_call[5], "101")
            self.assertTrue(manifest_path.is_file())

    def test_skips_already_exported_pilot_meshes(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            audit_path = root / "audit.json"
            audit_path.write_text(json.dumps({
                "renderer_reference_count": 1,
                "results": [{
                    "source_mesh": "Assets/Mesh/Arrows.asset",
                    "status": "bind_pose_match",
                    "joint_order": ["Root"],
                    "renderer": "Assets/PrefabInstance/Arrows.prefab",
                    "renderer_component_file_id": "10",
                }],
            }), encoding="utf-8")
            with patch.object(EXPORT, "export_mesh") as mocked_export:
                manifest = EXPORT.export_batch(
                    root, audit_path, root / "output", root / "reports",
                    root / "manifest.json",
                )
            self.assertEqual(manifest["candidate_rig_variant_count"], 0)
            self.assertEqual(manifest["export_count"], 0)
            mocked_export.assert_not_called()


if __name__ == "__main__":
    unittest.main()
