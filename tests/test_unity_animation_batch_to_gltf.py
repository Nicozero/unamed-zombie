import importlib.util
import sys
import unittest
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "tools"))

MODULE_PATH = ROOT / "tools" / "unity_animation_batch_to_gltf.py"
SPEC = importlib.util.spec_from_file_location("unity_animation_batch_to_gltf", MODULE_PATH)
BATCH = importlib.util.module_from_spec(SPEC)
assert SPEC.loader is not None
SPEC.loader.exec_module(BATCH)


class UnityAnimationBatchTests(unittest.TestCase):
    def test_selects_only_available_clips_from_exact_component(self):
        inventory = {
            "components": [
                {
                    "source_asset": "Assets/PrefabInstance/Zombie_Clown.prefab",
                    "game_object_name": "Zombie_Clown",
                    "component_file_id": "123",
                    "clip_references": [
                        {
                            "role": "available_clip",
                            "name": "Walk01",
                            "guid": "a" * 32,
                            "source": "Assets/AnimationClip/Walk01.anim",
                        },
                        {
                            "role": "available_clip",
                            "name": "Walk01 duplicate",
                            "guid": "b" * 32,
                            "source": "Assets/AnimationClip/Walk01.anim",
                        },
                        {
                            "role": "default_clip",
                            "name": "Default",
                            "guid": "c" * 32,
                            "source": "Assets/AnimationClip/Default.anim",
                        },
                    ],
                },
                {
                    "source_asset": "Assets/PrefabInstance/Other.prefab",
                    "game_object_name": "Zombie_Clown",
                    "component_file_id": "456",
                    "clip_references": [],
                },
            ]
        }
        component, clips = BATCH.select_component_clips(
            inventory,
            "Assets/PrefabInstance/Zombie_Clown.prefab",
            "Zombie_Clown",
        )
        self.assertEqual(component["component_file_id"], "123")
        self.assertEqual(len(clips), 1)
        self.assertEqual(clips[0]["name"], "Walk01")

    def test_rejects_ambiguous_component_selection(self):
        inventory = {
            "components": [
                {
                    "source_asset": "Assets/PrefabInstance/Zombie_Clown.prefab",
                    "game_object_name": "Zombie_Clown",
                    "clip_references": [{"role": "available_clip", "source": "a.anim"}],
                },
                {
                    "source_asset": "Assets/PrefabInstance/Zombie_Clown.prefab",
                    "game_object_name": "Zombie_Clown",
                    "clip_references": [{"role": "available_clip", "source": "b.anim"}],
                },
            ]
        }
        with self.assertRaisesRegex(ValueError, "expected one Animation component"):
            BATCH.select_component_clips(
                inventory,
                "Assets/PrefabInstance/Zombie_Clown.prefab",
                "Zombie_Clown",
            )

    def test_rejects_component_without_available_clips(self):
        inventory = {
            "components": [{
                "source_asset": "Assets/PrefabInstance/Zombie_Clown.prefab",
                "game_object_name": "Zombie_Clown",
                "clip_references": [],
            }]
        }
        with self.assertRaisesRegex(ValueError, "no available source clips"):
            BATCH.select_component_clips(
                inventory,
                "Assets/PrefabInstance/Zombie_Clown.prefab",
                "Zombie_Clown",
            )

    def test_output_slug_is_filesystem_safe(self):
        self.assertEqual(BATCH._slug("damage_OT01"), "damage_OT01")
        self.assertEqual(BATCH._slug("walk / attack"), "walk_attack")

    def test_output_filenames_follow_selected_game_object(self):
        self.assertEqual(
            BATCH._output_filenames("Zombie_Clown", "Walk01"),
            ("Zombie_Clown_Walk01.glb", "zombie_clown_walk01_pilot.json"),
        )
        self.assertEqual(
            BATCH._output_filenames("NPCSwat", "Take_Damage01"),
            ("NPCSwat_Take_Damage01.glb", "npcswat_take_damage01_pilot.json"),
        )


if __name__ == "__main__":
    unittest.main()
