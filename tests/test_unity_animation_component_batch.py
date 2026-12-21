import importlib.util
import json
import tempfile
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
    def test_batch_exit_code_distinguishes_success_partial_and_failure(self):
        base = {
            "clips_converted": 3,
            "clips_failed": 0,
            "components_failed": 0,
            "components_partial": 0,
        }
        self.assertEqual(BATCH._batch_exit_code(base), 0)
        partial = {**base, "clips_failed": 1, "components_partial": 1}
        self.assertEqual(BATCH._batch_exit_code(partial), 2)
        failed = {**base, "clips_converted": 0, "clips_failed": 3}
        self.assertEqual(BATCH._batch_exit_code(failed), 1)

    def test_preflight_counts_components_and_deduplicates_clip_files(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            prefab = root / "Assets" / "Enemy.prefab"
            clip = root / "Assets" / "Run.anim"
            prefab.parent.mkdir(parents=True)
            prefab.write_text("prefab", encoding="utf-8")
            clip.write_text("clip", encoding="utf-8")
            inventory = root / "inventory.json"
            inventory.write_text(json.dumps({"components": [
                {
                    "source_asset": "Assets/Enemy.prefab",
                    "clip_references": [
                        {"role": "available_clip", "source": "Assets/Run.anim"},
                        {"role": "available_clip", "source": "Assets/Run.anim"},
                    ],
                },
                {
                    "source_asset": "Assets/Enemy.prefab",
                    "clip_references": [
                        {"role": "available_clip", "source": "Assets/Run.anim"},
                    ],
                },
                {
                    "source_asset": "Assets/Empty.prefab",
                    "clip_references": [],
                },
            ]}), encoding="utf-8")
            report = BATCH.validate_batch_inputs(root, inventory)
            self.assertTrue(report["valid"])
            self.assertEqual(report["components_selected"], 2)
            self.assertEqual(report["source_assets_checked"], 1)
            self.assertEqual(report["unique_clips_checked"], 1)
            self.assertEqual(report["errors"], [])

    def test_preflight_scopes_validation_to_retry_component_keys(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            (root / "Assets").mkdir()
            (root / "Assets" / "Good.prefab").write_text("prefab", encoding="utf-8")
            (root / "Assets" / "Good.anim").write_text("clip", encoding="utf-8")
            inventory = root / "inventory.json"
            inventory.write_text(json.dumps({"components": [
                {
                    "source_asset": "Assets/Good.prefab",
                    "game_object_name": "Good",
                    "game_object_file_id": "10",
                    "component_file_id": "100",
                    "clip_references": [{"role": "available_clip", "source": "Assets/Good.anim"}],
                },
                {
                    "source_asset": "Assets/Missing.prefab",
                    "game_object_name": "Bad",
                    "game_object_file_id": "20",
                    "component_file_id": "200",
                    "clip_references": [{"role": "available_clip", "source": "Assets/Missing.anim"}],
                },
            ]}), encoding="utf-8")
            report = BATCH.validate_batch_inputs(
                root, inventory, {"Good_Good_100"}
            )
            self.assertTrue(report["valid"])
            self.assertEqual(report["components_selected"], 1)
            self.assertEqual(report["source_assets_checked"], 1)
            self.assertEqual(report["unique_clips_checked"], 1)

    def test_preflight_reports_missing_and_escaping_source_paths(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            inventory = root / "inventory.json"
            inventory.write_text(json.dumps({"components": [{
                "source_asset": "../outside.prefab",
                "clip_references": [
                    {"role": "available_clip", "source": "Assets/Missing.anim"},
                ],
            }]}), encoding="utf-8")
            report = BATCH.validate_batch_inputs(root, inventory)
            self.assertFalse(report["valid"])
            self.assertEqual(report["components_selected"], 1)
            self.assertEqual(len(report["errors"]), 2)
            self.assertTrue(any("escapes source root" in item for item in report["errors"]))
            self.assertTrue(any("missing animation clip" in item for item in report["errors"]))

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


    def test_retry_manifest_selects_only_failed_and_partial_components(self):
        with tempfile.TemporaryDirectory() as temp:
            manifest = Path(temp) / "previous.json"
            manifest.write_text(json.dumps({"components": [
                {"source_asset": "Assets/Scenes/Map.unity", "game_object": "cg_view",
                 "component_file_id": "123", "status": "failed"},
                {"source_asset": "Assets/Enemy.prefab", "game_object": "Zombie",
                 "component_file_id": "456", "status": "partial"},
                {"source_asset": "Assets/Enemy.prefab", "game_object": "Boss",
                 "component_file_id": "789", "status": "converted"},
            ]}), encoding="utf-8")
            self.assertEqual(
                BATCH.component_keys_from_manifest(manifest),
                {"Map_cg_view_123", "Enemy_Zombie_456"},
            )

    def test_component_key_filter_retries_only_requested_component(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            prefab = root / "Assets" / "Enemy.prefab"
            prefab.parent.mkdir(parents=True)
            prefab.write_text("prefab", encoding="utf-8")
            inventory = root / "inventory.json"
            components = []
            for name, file_id in (("EnemyA", "101"), ("EnemyB", "202")):
                components.append({
                    "source_asset": "Assets/Enemy.prefab",
                    "game_object_name": name,
                    "game_object_file_id": file_id,
                    "component_file_id": file_id,
                    "clip_references": [
                        {"role": "available_clip", "source": "Assets/Idle.anim"}
                    ],
                })
            inventory.write_text(json.dumps({"components": components}), encoding="utf-8")
            with patch.object(BATCH, "build_component_skeleton", return_value={"nodes": []}), \
                 patch.object(BATCH, "_json_only_glb", return_value=b"glb"), \
                 patch.object(BATCH, "convert_component_animations", return_value={
                     "clip_count": 1, "converted_count": 1, "failure_count": 0,
                     "failures": [],
                 }):
                result = BATCH.convert_all_components(
                    root, inventory, root / "out", root / "manifest.json",
                    {"Enemy_EnemyB_202"},
                )
            self.assertEqual(result["components_attempted"], 1)
            self.assertEqual(result["components_converted"], 1)
            self.assertEqual(result["components"][0]["game_object"], "EnemyB")
            self.assertEqual(result["selection"], ["Enemy_EnemyB_202"])

    def test_component_key_filter_rejects_unknown_key(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            inventory = root / "inventory.json"
            inventory.write_text(json.dumps({"components": []}), encoding="utf-8")
            with self.assertRaisesRegex(ValueError, "Unknown component keys"):
                BATCH.convert_all_components(
                    root, inventory, root / "out", root / "manifest.json",
                    {"missing_component"},
                )

    def test_partial_clip_failure_is_not_reported_as_fully_converted(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            source = root / "Assets" / "PrefabInstance" / "Zombie.prefab"
            source.parent.mkdir(parents=True)
            source.write_text("source prefab", encoding="utf-8")
            inventory = root / "inventory.json"
            inventory.write_text(json.dumps({"components": [{
                "source_asset": "Assets/PrefabInstance/Zombie.prefab",
                "game_object_name": "ZombieRoot",
                "game_object_file_id": "1",
                "component_file_id": "111",
                "enabled": True,
                "play_automatically": False,
                "wrap_mode": 2,
                "animate_physics": True,
                "culling_type": 0,
                "default_clip": {"file_id": 123, "guid": "a" * 32},
                "clip_references": [
                    {"role": "available_clip", "source": "Assets/Idle.anim"},
                    {"role": "available_clip", "source": "Assets/Attack.anim"},
                ],
            }]}), encoding="utf-8")
            output = root / "animations"
            manifest_path = root / "manifest.json"
            partial_result = {
                "clip_count": 2,
                "converted_count": 1,
                "failure_count": 1,
                "failures": [{"name": "Attack", "error": "unbound path"}],
            }
            with patch.object(BATCH, "build_component_skeleton", return_value={"nodes": []}), \
                 patch.object(BATCH, "_json_only_glb", return_value=b"glb"), \
                 patch.object(
                     BATCH,
                     "convert_component_animations",
                     side_effect=lambda *args, **kwargs: (
                         json.loads(args[1].read_text(encoding="utf-8")) and partial_result
                     ),
                 ):
                manifest = BATCH.convert_all_components(
                    root, inventory, output, manifest_path
                )

            self.assertEqual(manifest["components_attempted"], 1)
            self.assertEqual(manifest["components_converted"], 0)
            self.assertEqual(manifest["components_partial"], 1)
            self.assertEqual(manifest["components_failed"], 0)
            self.assertEqual(manifest["clips_attempted"], 2)
            self.assertEqual(manifest["clips_converted"], 1)
            self.assertEqual(manifest["clips_failed"], 1)
            self.assertEqual(manifest["components"][0]["status"], "partial")
            self.assertEqual(len(manifest["components"][0]["failures"]), 1)
            self.assertEqual(manifest["components"][0]["component_settings"], {
                "enabled": True,
                "play_automatically": False,
                "wrap_mode_unity": 2,
                "animate_physics": True,
                "culling_type_unity": 0,
                "default_clip": {"file_id": 123, "guid": "a" * 32},
            })


if __name__ == "__main__":
    unittest.main()
